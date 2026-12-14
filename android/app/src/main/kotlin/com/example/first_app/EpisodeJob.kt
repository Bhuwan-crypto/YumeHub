package com.example.first_app

import android.app.*
import android.app.job.*
import android.content.*
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.concurrent.Executors

class EpisodeJob : JobService() {
    @Volatile private var running: JobParameters? = null
    override fun onStartJob(params: JobParameters): Boolean {
        running = params
        worker.execute {
            try {
                if (running === params) poll(applicationContext) { running === params }
            } finally {
                Handler(Looper.getMainLooper()).post {
                    if (running === params) {
                        running = null
                        jobFinished(params, false)
                    }
                }
            }
        }
        return true
    }
    override fun onStopJob(params: JobParameters): Boolean {
        running = null
        return true
    }

    companion object {
        private const val JOB = 8472
        private const val CHANNEL = "episode_releases"
        private const val DAY = 86400000L
        private val worker = Executors.newSingleThreadExecutor()
        private fun prefs(c: Context) = c.getSharedPreferences("episode_alerts", Context.MODE_PRIVATE)
        private fun manager(c: Context) = c.getSystemService(NotificationManager::class.java)
        private fun scheduler(c: Context) = c.getSystemService(JobScheduler::class.java)
        private fun allowed(c: Context): Boolean {
            if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission("android.permission.POST_NOTIFICATIONS") != PackageManager.PERMISSION_GRANTED) return false
            if (Build.VERSION.SDK_INT >= 26 && manager(c).getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) return false
            return manager(c).areNotificationsEnabled()
        }

        @Synchronized private fun schedule(c: Context, active: Boolean) {
            val jobs = scheduler(c)
            if (!active) {
                jobs.cancel(JOB)
                manager(c).cancel(JOB)
            } else if (jobs.getPendingJob(JOB) == null) {
                val job = JobInfo.Builder(JOB, ComponentName(c, EpisodeJob::class.java))
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPeriodic(3 * 3600000L).setPersisted(true).build()
                check(jobs.schedule(job) == JobScheduler.RESULT_SUCCESS)
            }
        }

        private fun state(c: Context, owner: String): String {
            val p = prefs(c)
            return JSONObject().put("enabled", p.getBoolean("on:$owner", false))
                .put("allowed", allowed(c))
                .put("unread", p.getBoolean("unread:$owner", false))
                .put("items", JSONArray(p.getString("items:$owner", "[]")!!))
                .put("partial", p.getBoolean("partial:$owner", false))
                .put("last", p.getLong("last:$owner", 0L)).toString()
        }

        @Synchronized fun command(activity: Activity, method: String, payload: String, result: MethodChannel.Result) {
            val c = activity.applicationContext
            val p = prefs(c)
            val input = JSONObject(payload)
            val owner = input.getString("owner")
            val active = p.getString("owner", "")
            if (method == "sync") {
                if (active != owner) manager(c).cancel(JOB)
                val shows = input.getJSONArray("shows")
                val previous = JSONObject(p.getString("shows:$owner", "{}")!!)
                val next = JSONObject()
                for (i in 0 until shows.length()) {
                    val row = shows.getJSONObject(i)
                    val id = row.getString("id")
                    val since = previous.optJSONObject(id)?.optLong("since") ?: System.currentTimeMillis()
                    next.put(id, row.put("since", since))
                }
                p.edit().putString("owner",owner).putString("shows:$owner",next.toString()).apply()
                schedule(c, p.getBoolean("on:$owner",false) && next.length()>0)
            } else if (active != owner) {
                result.error("inactive","Account changed",null)
                return
            }
            when (method) {
                "stop" -> {
                    p.edit().remove("owner").apply()
                    schedule(c,false)
                }
                "enable" -> {
                    val on = input.getBoolean("value")
                    if (Build.VERSION.SDK_INT >= 26) manager(c).createNotificationChannel(
                        NotificationChannel(CHANNEL,"New episodes",NotificationManager.IMPORTANCE_DEFAULT))
                    p.edit().putBoolean("on:$owner",on).apply()
                    schedule(c,on && p.getString("shows:$owner","{}")!="{}")
                    if (on && Build.VERSION.SDK_INT >= 33 && !allowed(c)) {
                        activity.requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"),8473)
                    }
                }
                "settings" -> activity.startActivity(Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    android.net.Uri.parse("package:"+c.packageName)))
                "read" -> {
                    p.edit().putBoolean("unread:$owner",false).apply()
                    manager(c).cancel(JOB)
                }
                "refresh" -> {
                    worker.execute {
                        try {
                            poll(c) { p.getString("owner","")==owner }
                            val data = state(c,owner)
                            activity.runOnUiThread { result.success(data) }
                        } catch (_:Exception) {
                            activity.runOnUiThread { result.error("offline","Could not refresh",null) }
                        }
                    }
                    return
                }
            }
            result.success(state(c,owner))
        }

        private fun fetch(url:String, body:String?=null):String {
            val conn = URL(url).openConnection() as HttpURLConnection
            try {
                conn.connectTimeout=6000
                conn.readTimeout=8000
                conn.setRequestProperty("User-Agent","YumeHub/1.0 (Android)")
                conn.setRequestProperty("Accept","application/json")
                if(body!=null){
                    conn.doOutput=true
                    conn.setRequestProperty("Content-Type","application/json")
                    conn.outputStream.use { it.write(body.toByteArray()) }
                }
                check(conn.responseCode==200)
                return conn.inputStream.bufferedReader().use { it.readText() }
            } finally { conn.disconnect() }
        }
        private fun key(value:String) = value.lowercase(Locale.ROOT).filter {it.isLetterOrDigit()}
        private fun JSONObject.rows() = keys().asSequence().map {getJSONObject(it)}.toList()
        private fun JSONArray.rows() = (0 until length()).map {getJSONObject(it)}

        private fun poll(c: Context, live:()->Boolean) {
            val p=prefs(c)
            val owner=p.getString("owner","").orEmpty()
            if(owner.isEmpty() || !live())return
            val shows=JSONObject(p.getString("shows:$owner","{}")!!).rows()
            if(shows.isEmpty())return
            val now=System.currentTimeMillis()
            val floor=now-7*DAY
            val found=mutableListOf<JSONObject>()
            var failed=false
            fun add(show:JSONObject, stamp:Long, code:String, episode:String){
                if(stamp>now || stamp<floor || stamp<=show.getLong("since"))return
                val id=show.getString("id")
                found.add(JSONObject().put("key","$id/$code").put("id",id)
                    .put("name",show.getString("name")).put("episode",episode).put("at",stamp))
            }

            // Fetch the public schedule without sending anime titles or user identifiers.
            val anime=shows.filter {it.getString("id").startsWith("Anime:")}
            if(anime.isNotEmpty())try {
                val from=maxOf(floor,anime.minOf{it.getLong("since")})/1000
                for(page in 1..20){
                    if(!live())return
                    val query="""{ Page(page:$page, perPage:50) { pageInfo { hasNextPage }
                      airingSchedules(airingAt_greater:$from, airingAt_lesser:${now/1000}, sort:TIME_DESC) {
                      id episode airingAt media { title { english romaji native } startDate { year } } } } }"""
                    val json=JSONObject(fetch("https://graphql.anilist.co",JSONObject().put("query",query).toString()))
                        .getJSONObject("data").getJSONObject("Page")
                    for(row in json.getJSONArray("airingSchedules").rows()){
                        val media=row.optJSONObject("media")?:continue
                        val title=media.getJSONObject("title")
                        val names=listOf("english","romaji","native").mapNotNull { if(title.isNull(it))null else key(title.getString(it)) }
                        val year=media.optJSONObject("startDate")?.optString("year")
                        val ep=row.getInt("episode")
                        for(show in anime){
                            val name=key(show.getString("name"))
                            if(name.isEmpty() || name !in names || (show.optString("year").isNotEmpty() && show.optString("year")!=year))continue
                            if(ep>show.optInt("progress"))add(show,row.getLong("airingAt")*1000L,"a"+row.getInt("id"),"Episode $ep")
                        }
                    }
                    if(!json.getJSONObject("pageInfo").getBoolean("hasNextPage"))break
                }
            }catch (_:Exception){failed=true}
            val fmt=SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssXXX",Locale.US)
            val tv=shows.filter { it.getString("id").matches(Regex("tv:[0-9]+")) }
            val start=p.getInt("offset:$owner",0)
            var count=0
            for(i in tv.indices){
                if(!live())return
                if(System.currentTimeMillis()-now>90000){failed=true;break}
                val show=tv[(start+i)%tv.size]
                val id=show.getString("id").substringAfter(':')
                try{
                    val episodes=JSONArray(fetch("https://api.tvmaze.com/shows/$id/episodes"))
                    for((index,row) in episodes.rows().withIndex()){
                        if(index<show.optInt("progress")||row.isNull("airstamp")||row.isNull("number"))continue
                        val stamp=fmt.parse(row.getString("airstamp"))?.time?:continue
                        add(show,stamp,"t"+row.getInt("id"),"Season "+row.getInt("season")+" · Episode "+row.getInt("number"))
                    }
                }catch (_:Exception){failed=true}
                count++
                if(i<tv.lastIndex)Thread.sleep(550)
            }
            synchronized(this){
                if(!live()||p.getString("owner","")!=owner)return
                val latest=JSONObject(p.getString("shows:$owner","{}")!!)
                val old=JSONArray(p.getString("items:$owner","[]")!!).rows()
                val seen=old.map{it.getString("key")}.toSet()
                val fresh=found.filter{
                    val id=it.getString("id")
                    latest.optJSONObject(id)?.toString()==shows.firstOrNull{show->show.getString("id")==id}?.toString() && it.getString("key") !in seen
                }.distinctBy{it.getString("key")}.sortedByDescending{it.getLong("at")}
                val items=(fresh+old).sortedByDescending{it.getLong("at")}.filterIndexed{i,row->i<100||row.getLong("at")>=floor}
                p.edit().putLong("last:$owner",now).putBoolean("partial:$owner",failed)
                    .putInt("offset:$owner",if(tv.isEmpty())0 else (start+count)%tv.size)
                    .putString("items:$owner",JSONArray(items).toString())
                    .putBoolean("unread:$owner",fresh.isNotEmpty()||p.getBoolean("unread:$owner",false)).apply()
                if(fresh.isEmpty()||!p.getBoolean("on:$owner",false)||!allowed(c))return
                val open=PendingIntent.getActivity(c, JOB, Intent(c,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                @Suppress("DEPRECATION")
                val builder=if(Build.VERSION.SDK_INT>=26) Notification.Builder(c,CHANNEL) else Notification.Builder(c)
                val top=fresh.first()
                val summary=if(fresh.size==1) top.getString("episode")+" aired" else "${fresh.size} new episodes · Tap the bell for details"
                val notification=builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
                    .setContentTitle(top.getString("name")).setContentText(summary)
                    .setVisibility(Notification.VISIBILITY_PRIVATE).setAutoCancel(true).setContentIntent(open).build()
                try{manager(c).notify(JOB,notification)}catch(_:SecurityException){}
            }
        }
    }
}
