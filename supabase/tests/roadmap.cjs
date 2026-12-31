const assert=require('node:assert/strict');
module.exports=async(db,a,b)=>{
 const sync=async(user,patch={},seed={})=>(await db.query('select sync_roadmap($1,$2,$3,$4) as r',[user,'a'.repeat(64),seed,patch])).rows[0].r.marks;
 assert.deepEqual(await sync(a,{}, {'0':true}),{'0':true});
 assert.deepEqual(await sync(b),{});
 await sync(a,{'2':true});
 assert.deepEqual(await sync(a,{'0':false}),{'0':false,'2':true});
 assert.deepEqual(await sync(a,{}, {'0':true}),{'0':false,'2':true});
 await assert.rejects(sync(a,{'5':true}),/Invalid progress/);
 console.log('PASS roadmap isolation, merge, stale seed and invalid node');
};
