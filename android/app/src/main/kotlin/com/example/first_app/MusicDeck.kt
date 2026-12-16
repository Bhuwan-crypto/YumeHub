package com.example.first_app

import android.app.Activity
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class MusicDeck(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger,"yumehub/deck")
    private val audio = activity.getSystemService(AudioManager::class.java)
    private var pending: MethodChannel.Result? = null
    private val files = mutableListOf<Uri>()
    private var player: MediaPlayer? = null
    private var ready = false
    private var foreground = true
    private var token = 0
    private val focus = AudioManager.OnAudioFocusChangeListener { if (it < 0) pause() }
    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when(call.method){
                    "pick" -> {
                        if(pending!=null){ result.error("busy","Picker is open",null);return@setMethodCallHandler }
                        pending = result
                        activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply{
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type="audio/*"
                            putExtra(Intent.EXTRA_ALLOW_MULTIPLE,true)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }, 4840)
                    }
                    "load" -> {
                        stop()
                        token=call.argument<Int>("token")!!
                        val index=call.argument<Int>("index")!!
                        val p=MediaPlayer()
                        player=p
                        p.setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
                        p.setOnPreparedListener {
                            if(player===it) {
                                ready=true
                                if(foreground)try{play()}catch(_:Exception){failure()}
                            }
                        }
                        p.setOnCompletionListener {if(player===it)channel.invokeMethod("done",token)}
                        p.setOnErrorListener { mp,_,_ -> if(player===mp) failure(); true }
                        p.setDataSource(activity,files[index])
                        p.prepareAsync()
                        result.success(null)
                    }
                    "status" -> {
                        val p=player
                        result.success(if(ready&&p!=null) listOf(token,p.currentPosition,p.duration,p.isPlaying) else null)
                    }
                    "toggle" -> {if(ready){if(player?.isPlaying==true)pause() else play()};result.success(null)}
                    "seek" -> {if(ready)player?.seekTo(call.arguments as Int);result.success(null)}
                    "stop" -> {stop();result.success(null)}
                    "clear" -> {stop();files.clear();pending?.success(emptyList<String>());pending=null;result.success(null)}
                    else -> result.notImplemented()
                }
            }catch(_:Exception){
                if(call.method=="pick")pending=null
                if(call.method=="load")stop()
                result.error("audio","Could not play the selected audio",null)
            }
        }
    }
    @Suppress("DEPRECATION")
    private fun play(){
        if(audio.requestAudioFocus(focus,AudioManager.STREAM_MUSIC,AudioManager.AUDIOFOCUS_GAIN)==AudioManager.AUDIOFOCUS_REQUEST_GRANTED)player?.start()
    }
    private fun pause(){if(ready&&player?.isPlaying==true)player?.pause()}
    fun visible(value:Boolean){foreground=value;if(!value)pause()}
    private fun failure(){stop();channel.invokeMethod("failed",token)}
    @Suppress("DEPRECATION")
    private fun stop(){
        ready=false
        player?.release();player=null
        audio.abandonAudioFocus(focus)
    }
    fun dispose(){stop();channel.setMethodCallHandler(null)}
    fun picked(data:Intent?){
        val callback=pending?:return
        pending=null
        val names=mutableListOf<String>()
        val uris=mutableSetOf<Uri>()
        data?.data?.let{uris.add(it)}
        data?.clipData?.let{ c-> for(i in 0 until minOf(100,c.itemCount))c.getItemAt(i).uri?.let{uris.add(it)} }
        for(uri in uris){
            if(uri.scheme!="content"||files.contains(uri))continue
            val name=runCatching{activity.contentResolver.query(uri,arrayOf(OpenableColumns.DISPLAY_NAME),null,null,null)?.use{if(it.moveToFirst())it.getString(0) else null}}.getOrNull()
            files.add(uri)
            names.add(name?.substringBeforeLast('.')?:"Track ${files.size}")
        }
        callback.success(names)
    }
}