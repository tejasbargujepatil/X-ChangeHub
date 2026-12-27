// Receive-only. The app supplies a short-lived, event-scoped audience grant.
(() => {
  let sdk;
  function load() {
    if (window.AgoraRTC) return Promise.resolve(window.AgoraRTC);
    return sdk ??= new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.crossOrigin = 'anonymous';
      s.integrity = 'sha384-qKbHNYhP12HKDP+GUAj4aBx6fspVqtEZ11pqxsO/3RERcARuvD4Sg3hPxxu6HhVS';
      s.src = 'https://cdn.jsdelivr.net/npm/agora-rtc-sdk-ng@4.24.10/AgoraRTC_N-production.full.js';
      s.onload = () => resolve(window.AgoraRTC);
      s.onerror = () => {sdk = null; reject(Error('Video unavailable'));};
      document.head.append(s);
    });
  }
  window.xchViewer = (root) => {
    const el = (name, parent, css, text='') => {
      const n = document.createElement(name);
      n.style.cssText=css; n.textContent=text; parent.append(n); return n;
    };
    root.style.cssText='position:relative;display:block;width:100%;height:100%;background:black;color:white;font:15px system-ui';
    const grid=el('div',root,'position:absolute;inset:0;display:grid;gap:2px;grid-auto-rows:minmax(0,1fr);overflow:auto');
    const status=el('div',root,'position:absolute;top:45%;width:100%;text-align:center;pointer-events:none','Connecting…');
    const bar=el('div',root,'position:absolute;bottom:10px;right:12px;left:12px;display:flex;flex-wrap:wrap;justify-content:center;gap:8px');
    const button=(label)=>el('button',bar,'padding:12px 15px;border:1px solid #ffffff66;border-radius:24px;background:#181930dd;color:white;font:600 14px system-ui;cursor:pointer',label);
    const sound=button('Enable sound'),full=button('Fullscreen'),voice=button('Audio only');
    const tiles=new Map();
    let client,closed=false,audio=false,audioOnly=false;
    voice.disabled=true;
    const videos=new Map();
    const layout=()=>{
      grid.style.gridTemplateColumns='repeat('+Math.min(Math.max(1,tiles.size),Math.max(1,Math.ceil(Math.sqrt(tiles.size*root.clientWidth/Math.max(1,root.clientHeight)*0.5625))))+',minmax(0,1fr))';
      if(tiles.size<=1)grid.style.gridTemplateColumns='1fr';
      grid.style.gridAutoRows=tiles.size>4?'minmax(160px,1fr)':'minmax(0,1fr)';
      status.textContent=audioOnly?(audio?'Audio only':'Enable sound to listen'):tiles.size?'':'Waiting for a presenter';
    };
    const observer=new ResizeObserver(layout);observer.observe(root);
    const toggle=()=>{full.textContent=document.fullscreenElement===root?'Exit fullscreen':'Fullscreen';};
    document.addEventListener('fullscreenchange',toggle);
    full.onclick=async()=>{
      try{
        if(document.fullscreenElement===root)await document.exitFullscreen();
        else if(root.requestFullscreen)await root.requestFullscreen();
        else if(root.querySelector('video')?.webkitEnterFullscreen)root.querySelector('video').webkitEnterFullscreen();
        else throw Error();
      }catch{status.textContent='Fullscreen unavailable. Expand the browser window.';}
    };
    sound.onclick=()=>{
      audio=!audio;
      for(const u of client?.remoteUsers??[])if(u.audioTrack)audio?u.audioTrack.play():u.audioTrack.stop();
      sound.textContent=audio?'Mute':'Enable sound';layout();
    };
    const remove=(u,type)=>{
      if(type==='audio')return;
      tiles.get(u.uid)?.remove();tiles.delete(u.uid);layout();
    };
    return {
      async join(raw){
        const g=JSON.parse(raw);
        if(g.host!==false||!g.live)throw Error('Viewer access required');
        const rtc=await load();
        if(closed)return;
        client=rtc.createClient({mode:'live',codec:'vp8'});
        client.on('user-unpublished',(u,type)=>{if(type==='video')videos.delete(u.uid);remove(u,type);});
        client.on('user-left',u=>{videos.delete(u.uid);remove(u);});
        const subscribe=async(u,type)=>{
          if(closed||!['video','audio'].includes(type))return;
          try{
            await client.subscribe(u,type);
            if(closed)return;
            if(type==='audio'){if(audio)u.audioTrack?.play();return;}
            if(audioOnly||videos.get(u.uid)!==u){
              if(audioOnly)await client.unsubscribe(u,'video');
              return;
            }
            if(!u.videoTrack)return;
            remove(u);
            const tile=el('div',grid,'min-height:0;min-width:0;overflow:hidden');
            tiles.set(u.uid,tile);layout();
            u.videoTrack.play(tile,{fit:'contain'});
            // Allow temporary audio-only playback on a congested downlink.
            if(client.setStreamFallbackOption) {
              try { await client.setStreamFallbackOption(u.uid,2); } catch {}
            }
          }catch{if(!closed)status.textContent='Stream interrupted. Leave and rejoin.';}
        };
        client.on('user-published',(u,type)=>{
          if(closed)return;
          if(type==='video'){
            videos.set(u.uid,u);
            if(audioOnly)return;
          }
          return subscribe(u,type);
        });
        voice.onclick=async()=>{
          if(closed||voice.disabled)return;
          voice.disabled=true;
          audioOnly=!audioOnly;
          voice.textContent=audioOnly?'Show video':'Audio only';
          voice.setAttribute('aria-pressed',String(audioOnly));
          layout();
          try{
            await Promise.all([...videos.values()].map(async u=>{
              if(!audioOnly)return subscribe(u,'video');
              if(!tiles.has(u.uid))return;
              remove(u);
              await client.unsubscribe(u,'video');
            }));
          }catch{
            if(!closed)status.textContent='Could not switch video. Try again or rejoin.';
          }finally{if(!closed)voice.disabled=false;}
        };
        await client.setClientRole('audience',{level:2});
        if(closed)return;
        await client.join(g.appId,g.channel,g.token,g.rtcUid);
        if(closed)await client.leave();else {voice.disabled=false;layout();}
      },
      async renew(token){if(!closed)await client.renewToken(token);},
      close(){
        closed=true;observer.disconnect();document.removeEventListener('fullscreenchange',toggle);
        if(document.fullscreenElement===root)document.exitFullscreen().catch(()=>{});
        client?.leave().catch(()=>{});root.replaceChildren();tiles.clear();videos.clear();
      }
    };
  };
})();
