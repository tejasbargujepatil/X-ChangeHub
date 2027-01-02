// Isolated PGlite only. Never seed the hosted project.
const {PGlite}=require('@electric-sql/pglite');
const fs=require('node:fs'),assert=require('node:assert/strict');
(async()=>{
const db=new PGlite();
const exec=sql=>db.exec(sql);
const scalar=async sql=>Object.values((await db.query(sql)).rows[0])[0];
await exec(`create role anon;create role authenticated;create role service_role bypassrls;
 create schema auth;create table auth.users(id uuid primary key,email text);
 create function auth.uid() returns uuid language sql as $$select current_setting('test.uid')::uuid$$;
 grant usage on schema auth to authenticated;`);
for(const f of fs.readdirSync(__dirname+'/../migrations').sort())
 {
 const sql=fs.readFileSync(__dirname+'/../migrations/'+f,'utf8');
 // PGlite has no background scheduler. Execute the cleanup body directly.
 if(f==='20261217160100_clip_expiry.sql'||f==='20261227120100_interview_cleanup.sql'){
   const job=sql.split('$job$');
   assert.equal(job.length,3);
   await exec(job[1]);
 }else await exec(sql);
 }
assert.equal(await scalar("select amount_paise from plans where id='premium' and days=30"),49900);
const [a,b,c,x,y]=[1,2,3,4,5].map(i=>'00000000-0000-4000-8000-00000000000'+i);
await exec(`insert into auth.users values ('${a}'),('${b}'),('${c}');
set role service_role;
insert into profiles(id,display_name) select unnest(array['${a}','${b}','${c}']::uuid[]),'Test';`);
await exec(`begin;
reset role;
set local timezone='Asia/Kolkata';
insert into learning_awards(member,day,source,points) values
 ('${a}',current_date-9,'quiz',5),('${a}',current_date,'lesson',5),
 ('${b}',current_date,'challenge-example',5),('${c}',current_date,'visit',1);
insert into prepaid_receipts(id,user_id,provider,created_at) values
 ('first','${a}','play',now()-interval '3 days'),
 ('again','${a}','play',now()),('earlier','${b}','razorpay',now()-interval '40 days');
set role service_role;`);
assert.deepEqual(await scalar('select prepaid_summary()'),{
 play:2,web:0,members:1,weekly:2,previous:1,returning:1,eligible:1,converted:1
});
assert.equal(await scalar("select has_function_privilege('authenticated','public.prepaid_summary()','execute')"),false);
await exec(`rollback;
insert into skill_exchanges(id,requester_id,teacher_id,skill,status)
 values ('${x}','${a}','${b}','SQL','accepted'),('${y}','${a}','${b}','Dart','pending');
insert into chats values ('${x}');
insert into chat_members values ('${x}','${a}');
insert into messages(chat_id,sender_id,body) values ('${x}','${a}','hello');
insert into subscriptions values ('${b}',now()+interval '1 day');`);
await require('./roadmap.cjs')(db,a,b);await require('./interview.cjs')(db,a,b,c,x);await require('./group_events.cjs')(db,a,b,c,x,y);
await require('./mission_progress.cjs')(db,b,c);
const grant=(user,id=x)=>scalar(`select reserve_video('${user}','exchange','${id}')`);
assert.equal((await grant(c)).status,403);
assert.equal((await grant(a,y)).status,403);
const first=await grant(a);
assert.equal(first.remaining,900);
assert.equal((await grant(a)).status,429);
assert.equal((await grant(b)).remaining,null);
await exec(`update study_time set used=900,last_request=0,reserved_until=0 where user_id='${a}'`);
assert.equal((await grant(a)).status,410);
await exec(`reset role;set role authenticated;set test.uid='${a}'`);
for(const [table,n] of Object.entries({profiles:1,subscriptions:0,messages:1,skill_exchanges:2,study_time:1}))
 assert.equal(await scalar('select count(*)::int from '+table),n);
for(const sql of ['update study_time set used=0','delete from subscriptions','select * from staff_roles','select * from listing_content','select * from payments'])
 await assert.rejects(exec(sql),/permission denied/);
await assert.rejects(grant(a),/permission denied/);
await exec(`set test.uid='${c}'`);
for(const t of ['messages','skill_exchanges','study_time'])assert.equal(await scalar('select count(*)::int from '+t),0);
await exec('reset role;set role anon');
await assert.rejects(exec('select * from profiles'),/permission denied/);
const apply=user=>scalar(`select apply_prepaid('${user}','play','GPA.123456')`);
await assert.rejects(apply(a),/permission denied/);
await exec('reset role;set role service_role');
assert.equal(await apply(a),true);
const expiry=()=>scalar(`select expires_at::text from subscriptions where user_id='${a}'`);
const before=await expiry();
assert.equal(await apply(a),true);
assert.equal(await expiry(),before);
assert.equal(await apply(b),false);
assert.equal(await scalar(`select apply_prepaid('${a}','razorpay','order_12345')`),false);
await exec(`reset role;update auth.users set email='admin@example.invalid' where id='${a}';
insert into identity_map values('${a}','staff');
insert into staff_roles values('${a}','admin');set role authenticated`);
const manage=async(cmd,verified=true)=>(await db.query("select staff_manage('staff','admin@example.invalid',$1,$2) r",[verified,cmd])).rows[0].r;
const remove={action:'removeMember',id:b};
await assert.rejects(manage(remove),/permission denied/);
await assert.rejects(scalar('select monitor_snapshot()'),/permission denied/);
await exec('reset role;set role service_role');
assert.ok((await scalar('select monitor_snapshot()')).database_bytes>0);
assert.equal((await manage(remove,false)).access,'verify');
await assert.rejects(manage({...remove,id:a}),/Protected/);
await manage({action:'restrictMember',id:b,days:5});
assert.ok(await scalar('select restricted_until>now() from member_controls'));
await manage(remove);
assert.ok(await scalar('select removed from member_controls'));
await manage({action:'restoreMember',id:b});
assert.equal(await scalar('select count(*)::int from member_controls'),0);
await scalar(`select staff_console('staff','admin@example.invalid',true,'{"action":"save","kind":"Resource","title":"Example","details":"Description","published":true}')`);
const material=await scalar("select id from premium_materials where title='Example'");
await manage({action:'deleteMaterial',id:material});
assert.equal(await scalar("select count(*)::int from premium_materials where title='Example'"),0);
await exec(`reset role;update mentor_budget set until_at=now()-interval '1 hour',spent=5000,weekly=5000,week_end=now()+interval '3 days' where member='${b}';set role service_role`);
const budget=await scalar(`select coach_session('${b}','{"op":"view"}')`);
assert.equal(budget.sessionLeft,5000);
assert.equal(budget.remaining,4000);
const free=await scalar(`select coach_session('${c}','{"op":"view"}')`);
assert.equal(free.sessionLimit,1000);
assert.equal(free.weekLimit,5000);
const startup=()=>scalar("select startup_access('new','new@example.invalid',true)");
await exec(`reset role;insert into identity_map values('${b}','new');update profiles set created_at=now()-interval '2 days' where id='${a}';
insert into study_challenges(id,title,topic,prompt,choices,solution,explanation) values('${x}','Quiz','Skills','Choose',array['a','b','c','d'],0,'Why');set role service_role`);
assert.equal((await startup()).access,'member');
await manage(remove);
assert.equal((await startup()).access,'suspended');
await manage({action:'restoreMember',id:b});
const invite=async(user,code=null)=>(await db.query('select invite_points($1,$2) r',[user,code])).rows[0].r;
const {code}=await invite(a);
assert.equal((await invite(b,code)).claimed,false);
await exec(`reset role;insert into challenge_wins(member,challenge) values('${b}','${x}');set role service_role`);
assert.equal((await invite(b,(await invite(b)).code)).claimed,false);
assert.equal((await invite(b,code)).claimed,true);
assert.equal((await invite(b,code)).claimed,false);
assert.equal((await invite(a)).count,1);
await exec("reset role");
assert.equal(await scalar("select sum(points)::int from learning_awards where source like 'invite-%'"),50);
await db.close();console.log('PASS schema, isolation, quotas and permissions');
})().catch(e=>{console.error(e.message,e.detail,e.position);process.exitCode=1});
