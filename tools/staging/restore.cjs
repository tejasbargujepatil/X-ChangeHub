const {Client}=require('pg');
const assert=require('node:assert/strict');
(async()=>{
 const connection=new Client({host:__dirname,database:'postgres',user:'postgres'});
 await connection.connect();
 try{
 const check=await connection.query("select (select count(*) from profiles)::int as users,(select count(*) from identity_map)::int as links,has_function_privilege('authenticated','ops_control(text,text,boolean,jsonb)','execute') as unsafe");
 assert.deepEqual(check.rows[0],{users:10000,links:10000,unsafe:false});
 await connection.query('begin');
 await connection.query(`insert into prepaid_receipts(id,user_id,provider,created_at) values
 ('fixture-play',md5('1')::uuid,'play',now()),('fixture-web',md5('1')::uuid,'razorpay',now()),
 ('fixture-old',null,'play',now()-interval '31 days')`);
 await connection.query('set local role service_role');
 const summary=await connection.query(`select prepaid_summary() as totals,
 has_function_privilege('authenticated','prepaid_summary()','execute') as member,
 has_function_privilege('anon','prepaid_summary()','execute') as guest`);
 assert.deepEqual(summary.rows[0],{totals:{play:1,web:1,members:1},member:false,guest:false});
 await connection.query("insert into campuses(title,code) values('Test campus','ABCD12345678')");
 const league=async(i,op='board',code='ABCD12345678')=>(await connection.query('select campus_league(md5($1)::uuid,$2,$3) as board',[String(i),op,code])).rows[0].board;
 assert.equal((await league(1,'join','000000000000')).invalid,true);
 for(let i=1;i<=5;i++)await league(i,'join');
 await connection.query("select learning_day(md5('1')::uuid,'quiz'), learning_day(md5('1')::uuid,'lesson')");
 const board=await league(1);
 assert.equal(board.days,1);
 assert.deepEqual(board.leaders,[{title:'Test campus',score:1}]);
 assert.equal((await league(1,'leave')).mine,null);
 assert.deepEqual((await league(2)).leaders,[]);
 console.log('PASS campus invitation, single daily credit, privacy threshold and leave');
 await connection.query('rollback');
 console.log('PASS prepaid summary window, buyer deduplication and permissions');
 console.log('PASS cold restore, 10,000 profiles, identity links, restricted controls');
 }finally{await connection.end();}
})().catch(e=>{console.error(e.message);process.exitCode=1});
