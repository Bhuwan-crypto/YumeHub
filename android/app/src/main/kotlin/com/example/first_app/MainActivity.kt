package com.example.first_app

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var deck: MusicDeck? = null
    override fun onStart(){super.onStart();deck?.visible(true)}
    override fun onStop(){deck?.visible(false);super.onStop()}
    override fun onDestroy(){deck?.dispose();deck=null;super.onDestroy()}
    private val requestPhoto = 4732
    private val requestBanner = 4734
    private val requestList = 4735
    private var photoResult: MethodChannel.Result? = null

    private fun pickPhoto(result: MethodChannel.Result, code: Int = requestPhoto) {
        if (photoResult != null) {
            result.error("busy", "Photo picker already open", null)
            return
        }
        photoResult = result
        try {
            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                type = if (code == requestList) "*/*" else "image/*"
                if (code == requestList) putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json","text/json","application/xml","text/xml","text/plain","application/octet-stream"))
                addCategory(Intent.CATEGORY_OPENABLE)
            }, code)
        } catch (_: Exception) {
            photoResult = null
            result.error("picker", "Photo picker unavailable", null)
        }
    }

    // Decode a small thumbnail and re-encode only pixels, discarding location and EXIF.
    private fun thumbnail(uri: android.net.Uri, banner: Boolean): String {
        val bound = if (banner) 1440 else 512
        val bitmap = if (android.os.Build.VERSION.SDK_INT >= 28) {
            val src = android.graphics.ImageDecoder.createSource(contentResolver, uri)
            android.graphics.ImageDecoder.decodeBitmap(src) { decoder, info, _ ->
                val side = maxOf(info.size.width, info.size.height)
                decoder.setTargetSampleSize(maxOf(1, side / bound))
                decoder.allocator = android.graphics.ImageDecoder.ALLOCATOR_SOFTWARE
            }
        } else {
            val options = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
            contentResolver.openInputStream(uri).use {
                android.graphics.BitmapFactory.decodeStream(it, null, options)
            }
            options.inJustDecodeBounds = false
            while (maxOf(options.outWidth, options.outHeight) / options.inSampleSize > 768) {
                options.inSampleSize *= 2
            }
            requireNotNull(contentResolver.openInputStream(uri).use {
                android.graphics.BitmapFactory.decodeStream(it, null, options)
            })
        }
        if (banner) {
            val ratio = minOf(1.0, 1280.0 / bitmap.width, 1024.0 / bitmap.height)
            val small = android.graphics.Bitmap.createScaledBitmap(bitmap, maxOf(1,(bitmap.width*ratio).toInt()), maxOf(1,(bitmap.height*ratio).toInt()),true)
            val out = java.io.ByteArrayOutputStream()
            check(small.compress(android.graphics.Bitmap.CompressFormat.JPEG, 87, out))
            require(out.size() <= 1500000)
            return android.util.Base64.encodeToString(out.toByteArray(), android.util.Base64.NO_WRAP)
        }
        val side = minOf(bitmap.width, bitmap.height)
        val square = android.graphics.Bitmap.createBitmap(bitmap, (bitmap.width-side)/2,
            (bitmap.height-side)/2, side, side)
        val small = android.graphics.Bitmap.createScaledBitmap(square, 240, 240, true)
        val output = java.io.ByteArrayOutputStream()
        check(small.compress(android.graphics.Bitmap.CompressFormat.JPEG, 82, output))
        require(output.size() <= 98304)
        return android.util.Base64.encodeToString(output.toByteArray(), android.util.Base64.NO_WRAP)
    }

    private val requestExport = 4731
    private var pending: Pair<String, MethodChannel.Result>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        deck=MusicDeck(this,flutterEngine.dartExecutor.binaryMessenger)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "yumehub/player", StationPlayerFactory(this, flutterEngine.dartExecutor.binaryMessenger)
        )
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yumehub/episodes")
            .setMethodCallHandler { call, result ->
                try {
                    EpisodeJob.command(this, call.method, call.arguments as String, result)
                } catch (_: Exception) {
                    result.error("alerts","Episode alerts unavailable",null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yumehub/library")
            .setMethodCallHandler { call, result ->
                when {
                    call.method == "banner" -> pickPhoto(result, requestBanner)
                    call.method == "importList" -> pickPhoto(result, requestList)
                    call.method == "photo" -> pickPhoto(result)
                    call.method != "export" && call.method != "exportXml" -> result.notImplemented()
                    pending != null -> result.error("busy", "Export in progress", null)
                    call.arguments !is String -> result.error("invalid", "Missing library", null)
                    else -> {
                        pending = Pair(call.arguments as String, result)
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            val format = if (call.method == "exportXml") "xml" else "json"
                            type = "application/$format"
                            putExtra(Intent.EXTRA_TITLE, "YumeHub-library.$format")
                        }
                        try {
                            startActivityForResult(intent, requestExport)
                        } catch (_: Exception) {
                            pending = null
                            result.error("picker", "Document picker unavailable", null)
                        }
                    }
                }
            }
    }

    // Parse YumeHub's nested XML backup, preserving lists, numbers and text.
    private fun readObject(parser: org.xmlpull.v1.XmlPullParser): org.json.JSONObject {
        require(parser.depth <= 6)
        val out = org.json.JSONObject()
        while (parser.nextTag() == org.xmlpull.v1.XmlPullParser.START_TAG) {
            val field = parser.name
            require(!out.has(field) && out.length()<32)
            when(field) {
                "title","details" -> out.put(field,readObject(parser))
                "history","collections" -> {
                    val array = org.json.JSONArray()
                    while(parser.nextTag()==org.xmlpull.v1.XmlPullParser.START_TAG) {
                        require(array.length()<100000)
                        if(field=="history"){
                            require(parser.name=="event")
                            array.put(readObject(parser))
                        } else {
                            require(parser.name=="collection")
                            array.put(parser.nextText())
                        }
                    }
                    out.put(field,array)
                }
                "total","progress","score","section","percent" -> out.put(field,parser.nextText().toInt())
                "ended","favorite" -> out.put(field,parser.nextText().toBooleanStrict())
                else -> out.put(field,parser.nextText())
            }
        }
        return out
    }

    // Never resolve DTDs or external entities.
    private fun readList(uri: android.net.Uri): String {
        val bytes = java.io.ByteArrayOutputStream()
        requireNotNull(contentResolver.openInputStream(uri)).use { input ->
            val buffer = ByteArray(8192)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                require(bytes.size()+n <= 8*1024*1024)
                bytes.write(buffer,0,n)
            }
        }
        val xml = bytes.toString("UTF-8").removePrefix("\uFEFF")
        if (xml.trimStart().let { it.startsWith("{") || it.startsWith("[") }) return xml
        require(!xml.contains("<!DOCTYPE",true) && !xml.contains("<!ENTITY",true) && !xml.contains('\u0000'))
        val parser = android.util.Xml.newPullParser()
        parser.setFeature(org.xmlpull.v1.XmlPullParser.FEATURE_PROCESS_DOCDECL,false)
        parser.setInput(xml.reader())
        val items = org.json.JSONArray()
        var row: org.json.JSONObject? = null
        var depth = 0
        val fields = setOf("series_animedb_id","manga_mangadb_id","series_title","manga_title","series_episodes",
            "manga_chapters","my_watched_episodes","my_read_chapters","my_read_volumes","my_status","my_score",
            "my_start_date","my_finish_date","my_tags","my_comments","my_rewatching","my_rereading",
            "name","title","kind","type","progress","score","status","total","favorite","notes","collections")
        while (parser.next() != org.xmlpull.v1.XmlPullParser.END_DOCUMENT) {
            require(parser.depth <= 20)
            if (parser.eventType == org.xmlpull.v1.XmlPullParser.START_TAG) {
                val tag = parser.name.lowercase(java.util.Locale.ROOT)
                if (parser.depth == 1 && tag == "yumehub") {
                    require(parser.getAttributeValue(null,"version")=="2")
                    val entries = org.json.JSONArray()
                    while(parser.nextTag()==org.xmlpull.v1.XmlPullParser.START_TAG){
                        require(parser.name=="entry" && entries.length()<10000)
                        entries.put(readObject(parser))
                    }
                    while(parser.next()!=org.xmlpull.v1.XmlPullParser.END_DOCUMENT) require(parser.isWhitespace)
                    return org.json.JSONObject().put("format","yumehub.library").put("version",2)
                        .put("entries",entries).toString()
                }
                if (row == null && tag in setOf("anime","manga","manhwa","entry","item")) {
                    depth = parser.depth
                    row = org.json.JSONObject().put("element",tag)
                    for(i in 0 until parser.attributeCount) {
                        val key=parser.getAttributeName(i)
                        if (key in fields) row.put(key,parser.getAttributeValue(i).take(4096))
                    }
                } else if (row != null && parser.depth == depth+1 && tag in fields) {
                    val value=parser.nextText().trim()
                    require(value.length<=65536)
                    row.put(tag,value)
                }
            } else if (parser.eventType == org.xmlpull.v1.XmlPullParser.END_TAG && row!=null && parser.depth==depth) {
                require(items.length()<10000)
                items.put(row)
                row=null
            }
        }
        require(items.length()>0)
        return items.toString()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if(requestCode==4840){deck?.picked(if(resultCode==Activity.RESULT_OK)data else null);return}
        if (requestCode == requestPhoto || requestCode == requestBanner || requestCode == requestList) {
            val result = photoResult ?: return
            photoResult = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null || uri.scheme != "content") {
                result.success(null)
                return
            }
            Thread {
                val photo = try {
                    if (requestCode == requestList) readList(uri) else thumbnail(uri, requestCode == requestBanner)
                } catch (_: Exception) { null }
                runOnUiThread {
                    if (photo == null && requestCode == requestList) result.error("list", "Cannot read library", null)
                    else if (photo == null) result.error("image", "Cannot read image", null)
                    else result.success(photo)
                }
            }.start()
            return
        }
        if (requestCode != requestExport) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val (json, result) = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || uri.scheme != "content") {
            result.success(false)
            return
        }
        Thread {
            val success = try {
                val stream = requireNotNull(contentResolver.openOutputStream(uri, "wt"))
                stream.bufferedWriter(Charsets.UTF_8).use { it.write(json) }
                true
            } catch (_: Exception) {
                false
            }
            runOnUiThread {
                if (success) result.success(true)
                else result.error("write", "Could not write library", null)
            }
        }.start()
    }
}


