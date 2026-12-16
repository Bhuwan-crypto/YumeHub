package com.example.first_app

import android.app.Activity
import android.content.Context
import android.graphics.Bitmap
import android.view.View
import android.view.ViewGroup
import android.webkit.*
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class StationPlayerFactory(private val activity: Activity, private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, id: Int, args: Any?): PlatformView =
        StationPlayer(context, activity, messenger, id, args as Map<*, *>)
}

private class StationPlayer(context: Context, private val activity: Activity,
    messenger: BinaryMessenger, id: Int, args: Map<*, *>) : PlatformView {
    private val view = WebView(context)
    private val channel = MethodChannel(messenger, "yumehub/player/$id")
    private val source = args["source"] as String
    private val music = args["music"] == true
    private val gogoUrl = source.removePrefix("gogo:").takeIf { source.startsWith("gogo:https://") }
    private var full: View? = null
    private var callback: WebChromeClient.CustomViewCallback? = null
    private var disposed = false
    private var failed = false

    private fun closeFull() {
        val v = full ?: return
        full = null
        (v.parent as? ViewGroup)?.removeView(v)
        callback?.onCustomViewHidden()
        callback = null
    }

    init {
        val seconds = (args["start"] as? Number)?.toInt()?.coerceIn(0,86400) ?: 0
        val origin = "https://${activity.packageName}"
        view.setBackgroundColor(0xff0b0b14.toInt())
        view.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = false
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
            javaScriptCanOpenWindowsAutomatically = false
            setSupportMultipleWindows(true)
            mediaPlaybackRequiresUserGesture = false
        }
        // No JavaScript bridge, app tokens or account data are exposed to sites.
        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(v: WebView, request: WebResourceRequest): Boolean {
                val uri = request.url
                if (uri.scheme != "https") return true
                if (!request.isForMainFrame) return false
                return true
            }
            override fun onPageStarted(v: WebView, url: String?, icon: Bitmap?) {
                failed = false
            }
            override fun onReceivedError(v: WebView, r: WebResourceRequest, e: WebResourceError) {
                if (r.isForMainFrame || r.url.toString() == gogoUrl) failed = true
            }
            override fun onReceivedHttpError(v: WebView, r: WebResourceRequest, e: WebResourceResponse) {
                if (r.isForMainFrame || r.url.toString() == gogoUrl) failed = true
            }
        }
        view.webChromeClient = object : WebChromeClient() {
            override fun onShowCustomView(v: View, cb: CustomViewCallback) {
                if (full != null) { cb.onCustomViewHidden(); return }
                full = v
                callback = cb
                activity.addContentView(v, FrameLayout.LayoutParams(-1,-1))
            }
            override fun onHideCustomView() = closeFull()
        }
        channel.setMethodCallHandler { call, result ->
            when(call.method) {
                "back" -> when {
                    full != null -> { closeFull(); result.success(true) }
                    else -> result.success(false)
                }
                "pause" -> {
                    view.evaluateJavascript("window.stopMedia && stopMedia()",null)
                    view.onPause()
                    result.success(null)
                }
                "toggleMusic" -> {
                    view.onResume()
                    view.evaluateJavascript("window.toggleMusic && toggleMusic()",null)
                    result.success(null)
                }
                "resume" -> {view.onResume();result.success(null)}
                "status" -> when {
                    failed -> result.success("[0,0,-2]")
                    else -> view.evaluateJavascript("window.mediaStatus ? mediaStatus() : [0,0,-1]") { result.success(it) }
                }
                else -> result.notImplemented()
            }
        }
        run {
            val direct = when(source) {
                "gatana" -> "https://archive.org/download/namakura-gatana-1917/Namakura%20Gatana%201917%20restoration.ia.mp4"
                "gatana-commons" -> "https://upload.wikimedia.org/wikipedia/commons/b/bf/Kouichi_Jun'ichi_-_Namakura_Gatana_(1917)_-_4-minute_restored_version.webm"
                "taro" -> "https://upload.wikimedia.org/wikipedia/commons/8/83/Tar%C3%B4-san_no_kisha_(1929).webm"
                "bunny" -> "https://media.w3.org/2010/05/bunny/movie.mp4"
                "sintel" -> "https://media.w3.org/2010/05/sintel/trailer.mp4"
                "blender" -> "https://download.blender.org/durian/trailer/sintel_trailer-480p.mp4"
                else -> null
            }
            val head = """<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1">
              <style>body,html,iframe,video,#player{margin:0;width:100%;height:100%;border:0;background:#000;overflow:hidden}</style>"""
            val embed = Regex("(ani|nika):([1-9][0-9]{0,6}):([1-9][0-9]{0,3}):(sub|dub)").matchEntire(source)
            val content = if (gogoUrl != null) {
                val escaped = android.text.TextUtils.htmlEncode(gogoUrl)
                """<iframe id="player" sandbox="allow-scripts allow-same-origin allow-presentation" allow="fullscreen; autoplay" allowfullscreen src="$escaped"></iframe>
                <script>
                const f=document.getElementById("player");
                let statusCode=-1;
                const timer=setTimeout(()=>{if(statusCode===-1)statusCode=-2},12000);
                f.addEventListener("load",()=>{if(statusCode===-1)statusCode=0});
                f.onerror=()=>{statusCode=-2};
                window.addEventListener("message",e=>{
                    if(e.source!==f.contentWindow||e.origin!==new URL(f.src).origin||!e.data)return;
                    if(e.data.event==="error")statusCode=-2;
                    if(e.data.event==="play"||e.data.event==="playing")statusCode=1;
                    if(e.data.event==="ended")statusCode=4;
                });
                function mediaStatus(){return [0,0,statusCode]}
                </script>"""
            } else if (embed != null) {
                val (host, title, episode, lang) = embed.destructured
                val ani = host == "ani"
                val base = if (ani) "https://anilink.cc" else "https://nikastream.blog"
                val path = if (ani) "/watch/$title/$episode?variant=$lang" else "/embed/ani/$title/$episode/$lang"
                """<iframe id="player" sandbox="allow-scripts allow-same-origin allow-presentation" allow="fullscreen; autoplay" allowfullscreen></iframe>
                <script>
                const f=document.getElementById('player');
                let state=-1,pos=0,len=0;
                const onFailure=()=>{state=-2};
                const timer=setTimeout(()=>{if(state===-1)onFailure()},18000);
                window.addEventListener('message', e=>{
                  if(e.origin!=='$base'||e.source!==f.contentWindow||!e.data||typeof e.data!=='object')return;
                  const d=e.data;
                  let name,p;
                  if($ani){
                    if(typeof d.type!=='string'||!d.type.startsWith('anilink-player:'))return;
                    name=d.type.slice(15);p=d.payload||{};
                  }else{
                    if(d.source!=='nikastream')return;
                    name=d.event;p=d;
                  }
                  if(name==='error'){onFailure();return}
                  if(name==='ready'||name==='pause')state=2;
                  if(name==='play'||name==='time'||name==='progress'||name==='watching-log')state=1;
                  if(name==='ended'||name==='complete')state=4;
                  let current=Number(p.currentTime??p.time??p.position);
                  let duration=Number(p.duration);
                  if(Number.isFinite(current)&&current>=0&&current<86400)pos=current;
                  if(Number.isFinite(duration)&&duration>0&&duration<86400)len=duration;
                });
                f.onerror=onFailure;
                f.src='$base$path';
                function mediaStatus(){return [pos,len,state]}
                </script>"""
            } else if (direct != null) {
                """<video id="player" playsinline controls preload="metadata" src="$direct"></video>
                <script>let p=document.querySelector('video');
                p.onloadedmetadata=()=>{if($seconds<p.duration)p.currentTime=$seconds};
                function stopMedia(){p.pause()}
                function mediaStatus(){return [p.currentTime,p.duration||0,p.error?-2:p.ended?4:p.paused?2:1]}</script>"""
            } else {
                require(Regex("[a-zA-Z0-9_-]{11}").matches(source))
                """<div id="player"></div><script>
                let p,ready=false,broken=false;
                function onYouTubeIframeAPIReady(){
                  p=new YT.Player('player',{videoId:'$source',width:'100%',height:'100%',
                  playerVars:{autoplay:${if (music) 1 else 0},playsinline:1,start:$seconds,origin:'$origin',controls:1,fs:1},
                  events:{onReady:()=>{ready=true},onError:()=>{broken=true}}})}
                function stopMedia(){if(ready)p.pauseVideo()}
                function toggleMusic(){if(!ready)return; if([1,3].includes(p.getPlayerState()))p.pauseVideo();else p.playVideo()}
                function mediaStatus(){if(broken)return [0,0,-2];if(!ready)return [0,0,-1];
                  let s=p.getPlayerState();return [p.getCurrentTime()||0,p.getDuration()||0,s===0?4:s===-1?2:s]}
                </script><script src="https://www.youtube.com/iframe_api"></script>"""
            }
            view.loadDataWithBaseURL("$origin/",head+content,"text/html","UTF-8",null)
        }
    }
    override fun getView(): View = view
    override fun dispose() {
        if (disposed) return
        disposed = true
        channel.setMethodCallHandler(null)
        closeFull()
        view.stopLoading()
        view.destroy()
    }
}
