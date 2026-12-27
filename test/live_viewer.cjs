// Run with node test/live_viewer.cjs [path-to-chromium] after installing Studio dependencies.
const {chromium}=require(process.cwd()+'/studio/node_modules/playwright-core');
const assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({executablePath:process.argv[2],headless:true});
 try{
 const p=await browser.newPage();p.setDefaultTimeout(3500);
 await p.setContent('<body style="margin:0;height:100vh"><main></main>');
 await p.addScriptTag({path:'web/live-viewer.js'});
 await p.evaluate(async()=>{
 const handlers={};
 window.AgoraRTC={createClient(){return {on:(k,f)=>handlers[k]=f,subscribe:async()=>{},unsubscribe:async(u,t)=>window.dropped=[u.uid,t],setClientRole:async (r,o)=>{window.role=r;window.level=o.level},setStreamFallbackOption:async(uid,n)=>window.fallback=[uid,n],join:async()=>{},leave:async()=>window.left=true,renewToken:async()=>window.renewed=true}}};
 window.player=xchViewer(document.querySelector('main'));
 await player.join(JSON.stringify({host:false,live:true}));
 await handlers['user-published']({uid:3,videoTrack:{play:(el,opts)=>{window.mode=opts.fit;el.append(document.createElement('video'))}}},'video');
 await player.renew('fixture');
 });
 assert.deepEqual(await p.evaluate(()=>[role,mode,renewed,level,fallback]),['audience','contain',true,2,[3,2]]);
 for(const [width,height] of [[360,800],[1280,720],[1920,1080],[800,360]]){
 await p.setViewportSize({width,height});
 await p.getByText('Fullscreen',{exact:true}).click();
 await p.waitForFunction(()=>!!document.fullscreenElement);
 await p.getByText('Exit fullscreen').click();
 await p.waitForFunction(()=>!document.fullscreenElement);
 console.log('PASS',width,height);
 }
 await p.getByText('Audio only',{exact:true}).click();
 assert.deepEqual(await p.evaluate(()=>window.dropped),[3,'video']);
 assert.equal(await p.locator('video').count(),0);
 await p.getByText('Show video',{exact:true}).click();
 await p.locator('video').waitFor({state:'attached'});
 await p.evaluate(()=>player.close());assert.ok(await p.evaluate(()=>left));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
