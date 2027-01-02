import 'dart:async';
import 'prepaid.dart';

import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const premiumPaise = 49900;
bool isPremiumPlan(Map<String,dynamic> p) => p['id']=='premium' && p['amount']==premiumPaise && p['days']==30;
const testRelease = bool.fromEnvironment("HUB_TEST_RELEASE");
const preview = kDebugMode && bool.fromEnvironment('HUB_PREVIEW');
const useSupabaseHub = String.fromEnvironment('STUDIO_ORIGIN') == '';
const hubHost = String.fromEnvironment('XCH_SUPABASE_HOST',defaultValue:'upctrgobbtdcuedvgauo.supabase.co');
final learningEndpoint = Uri.https(hubHost,'/functions/v1/learning');
const modes = ['Theory','Practical','Real-world projects','Peer discussion'];
typedef Data = Map<String,dynamic>;
String clockTime(int seconds)=>'${(seconds~/60).toString().padLeft(2,'0')}:${(seconds%60).toString().padLeft(2,'0')}';
int indiaDay(DateTime instant)=>(instant.millisecondsSinceEpoch+19800000)~/86400000;
class MissingEventProfile implements Exception {}
class HubError implements Exception{
 final String message;
 HubError(this.message);
 @override String toString()=>message;
}

Data mobileRequest(String endpoint,Data body)=>{...body,'action':endpoint,if(endpoint=='mentor')'provider':'jarvislabs'};

class VerificationNeeded extends HubError {
 VerificationNeeded():super('Verify your email, then refresh here. Your draft will stay on this screen.');
}

class Growth extends ChangeNotifier{
 Growth(this.guest);
 final bool guest;
 bool get demo=>preview;
 Data data={};
 List<Data> catalog=[];
 List<Data> plans=[];
 String? error;
 bool loaded=false;
 String? get owner => guest ? null : FirebaseAuth.instance.currentUser?.uid;
 String? session;
 late SharedPreferences prefs;
 late String key;
 late final billing=Prepaid(this);
 Timer? expiry;
 Data? cachedDay;
 Future<void> rememberDay(String uid,Data daily)async{
  final summary={for(final k in ['date','points','streak'])k:daily[k]};
  if(summary['date'] is! String || summary['points'] is! int || summary['streak'] is! int)return;
  cachedDay=summary;
  try{await (await SharedPreferences.getInstance()).setString('daily.summary.$uid',jsonEncode(summary));}catch(_){}
 }
 int generation=0;
 bool closed=false;
 @override void dispose(){closed=true;expiry?.cancel();billing.dispose();super.dispose();}
 void changed(){if(!closed)notifyListeners();}
 bool get premium=>(demo || !guest) && data['premium']==true && (demo || (data['expires'] is int && data['expires'] > DateTime.now().millisecondsSinceEpoch));
 int get remaining=>data['remaining']??900;
 Data? get path=>data['path'];
 Future<void> save()async{
  changed();
  if(demo)await prefs.setString(key,jsonEncode(data));
 }
 Future<bool> checkInterviewEmail({required bool send}) async {
  final user=FirebaseAuth.instance.currentUser;
  if(user==null || user.uid!=owner) throw HubError('Sign in again.');
  await user.reload().timeout(const Duration(seconds:12));
  final current=FirebaseAuth.instance.currentUser;
  if(current==null || current.uid!=user.uid) throw HubError('Account changed.');
  if(current.emailVerified){
   await current.getIdToken(true).timeout(const Duration(seconds:12));
   if(owner!=current.uid) throw HubError('Account changed.');
   return true;
  }
  if(send) await current.sendEmailVerification().timeout(const Duration(seconds:12));
  return false;
 }
 Future<dynamic> request(String endpoint,[Data body=const {},String? bearer])async{
  final viaHub=useSupabaseHub||endpoint=='groupEvent'||endpoint=='interview'||endpoint=='audioInterview';
  const origin=String.fromEnvironment('STUDIO_ORIGIN');
  final base=Uri.parse(origin.isEmpty&&kIsWeb?Uri.base.origin:origin);
  if(!viaHub && base.scheme!='https'&&!['localhost','127.0.0.1'].contains(base.host))throw HubError('Learning services need a secure server connection.');
  if(endpoint=='checkout' && !(useSupabaseHub && testRelease && !guest && !demo &&
      data['testCheckout']==true && data['adminSandbox']==true && body['plan']==true &&
      body['product']=='premium' && body['quoted']==premiumPaise && plans.any(isPremiumPlan))) {
    throw HubError('Purchases are closed during the free pilot.');
  }
  final identity=owner;
  final access=viaHub?await FirebaseAuth.instance.currentUser?.getIdToken():bearer??session;
  if(viaHub && (access==null||identity!=owner))throw HubError('Please sign in again.');
  final r=await http.post(viaHub?learningEndpoint:base.replace(path:'/api/$endpoint'),headers:{'Authorization':'Bearer $access','Content-Type':'application/json'},body:jsonEncode(viaHub?mobileRequest(endpoint,body):body)).timeout(const Duration(seconds:50));
  if(endpoint=='audioInterview' && r.statusCode!=200)throw HubError(r.statusCode==429?'One streaming start per hour. Voice mode is available.':'Stream unavailable. Check verification or use Voice mode.');
  if(endpoint=='interview' && r.statusCode==403 && body['op']=='practice' && identity==owner)throw VerificationNeeded();
  if(endpoint=='interview' && r.statusCode!=200)throw HubError(const {
    400:'Check the interview fields and answer length.',
    401:'Sign in again to start your interview.',
    403:'Check your verified email and interview access.',
    409:'Finish setting up your profile and try again.',
    423:'Account access is suspended.',
    429:'Wait five seconds before trying again.',
    502:'The interviewer could not finish this turn. Your draft is saved on this screen. Try again.',
    503:'AI interviews are temporarily unavailable. Please try later.',
  }[r.statusCode]??'Interview unavailable. Your draft is still here.');
  if(endpoint=='groupEvent' && ['list','manage'].contains(body['op']) && r.statusCode==409) throw MissingEventProfile();
  if(endpoint=='groupEvent' && r.statusCode!=200)throw HubError(const {400:'Check the event details and local start time.',401:'Your session expired. Sign in again.',403:'Check your verified email and event permissions.',404:'Event ended or no longer published.',409:'Event or profile changed. Refresh and retry.',423:'Account access is suspended.',429:'Wait a moment and retry.'}[r.statusCode]??'Event service unavailable. Tap to retry.');
  if(r.statusCode!=200)throw HubError(const {401:'Sign in again to continue.',403:'Access restricted. Check your plan and verified email.',409:'Seat unavailable or another room is still active.',410:'Daily study time used. Resets at midnight IST.',429:'Please wait a moment and retry.'}[r.statusCode]??'Service unavailable. Please retry.');
  if(identity!=owner)throw HubError('Account changed.');
  return jsonDecode(r.body);
 }
 void scheduleExpiry(){
  expiry?.cancel();
  if(!premium || demo)return;
  final left=DateTime.fromMillisecondsSinceEpoch(data['expires']).difference(DateTime.now());
  // Browsers cap a single timeout at about 24 days.
  const day=Duration(days:1);
  expiry=Timer(left>day?day:left,(){
   if(premium){scheduleExpiry();}else{changed();}
  });
 }
 Future<void> load()async{
  final requestId=++generation;
  if(!demo && data['uid']!=owner){
   cachedDay=null;data={};plans=[];catalog=[];loaded=false;session=null;expiry?.cancel();
  }
  error=null;
  try{
   if(demo){
    key='hub_test_2_${guest?"guest":FirebaseAuth.instance.currentUser?.uid}';
    prefs=await SharedPreferences.getInstance();
    data=jsonDecode(prefs.getString(key)??'{}');
    final day=indiaDay(DateTime.now());
    if(data['day']!=day){data['day']=day;data['remaining']=900;}
    plans=[{'title':'Premium','id':'premium','amount':premiumPaise,'days':30}];
    catalog=[];
    for(final row in [
     ['mentor','Asha Rao','Cloud architect · Review your portfolio and practise a technical interview.',59900,''],
     ['mentor','Dev Shah','Product designer · Bring a case study for a 45-minute critique.',39900,''],
     ['workshop','Publish your portfolio','Build a public project page with a live instructor.',19900,''],
     ['training','From code to cloud','Two practical labs on pipelines and monitoring.',39900,''],
     ['meetup','Pune builders','Share your project and meet other learners.',9900,'Pune · Demo Hall']
    ]){
     final i=catalog.length;
     catalog.add({'kind':row[0],'title':row[1],'details':row[2],'amount':row[3],'venue':row[4],'id':'slot$i','seats':i<2?1:12,'booked':data['slot$i']==true,'dates':List.generate(i==3?2:1,(j)=>DateTime.fromMillisecondsSinceEpoch((day+2+i+j)*86400000+43200000,isUtc:true).toIso8601String())});
    }
    await save();
   }else{
    if(useSupabaseHub){
     final uid=owner;
     Data account;
     try{
       account=await request('account').timeout(const Duration(seconds:15));
     }on Exception catch(e){
       if(e is! TimeoutException && e is! http.ClientException)rethrow;
       if(closed || requestId!=generation || owner!=uid)return;
       await Future<void>.delayed(const Duration(milliseconds:500));
       if(closed || requestId!=generation || owner!=uid)return;
       try{account=await request('account').timeout(const Duration(seconds:12));}
       catch(_){
         try{
           final raw=(await SharedPreferences.getInstance()).getString('daily.summary.$uid');
           if(raw!=null && requestId==generation && owner==uid)cachedDay=jsonDecode(raw);
         }catch(_){}
         rethrow;
       }
     }
     if(closed || requestId!=generation)return;
     if(account['uid']!=owner)throw HubError('Sign in again.');
     data=account;
     if(uid!=null && data['daily'] is Data)unawaited(rememberDay(uid,data['daily']));
     scheduleExpiry();
     plans=List<Data>.from(account['plans']??[]);
     catalog=List<Data>.from(account['catalog']??[]);
    }else{
    final token=await FirebaseAuth.instance.currentUser!.getIdToken();
    final ticket=await request('handoff',{},token);
    session=(await request('redeem',{},ticket['ticket']))['session'];
    data=await request('account');
    plans=List<Data>.from(data['plans']);
    catalog=List<Data>.from(await request('catalog'));
    if(premium){final plan=await request('path');if(plan['result']!=null)data['path']=plan;}
    }
   }
  }catch(e){if(requestId!=generation)return;error=e is HubError?e.message:'Could not refresh learning services.';}
  loaded=true;changed();
 }
 Future<void> simulate(String id)async{
  if(!demo)throw StateError('Preview only');
  data[id]=true;
  await save();await load();
 }
 Future<void> createPlan(Data profile,String feedback)async{
  if(!premium)throw HubError('Premium required');
  if(!demo){data['path']=await request('path',{...profile,'feedback':feedback});}
  else{
   final g=profile['goal'],h=profile['hours'],first=profile['rank'][0];
   final topics=profile['level']=='beginner'?['core vocabulary','tools','a guided project','portfolio presentation']:['role requirements','a prototype','testing and feedback','interview practice'];
   data['path']={'profile':profile,'result':{'gaps':['Applied $g skills','Evidence of impact','Peer feedback'],'weeks':topics.map((t)=><String,dynamic>{
    'read':'Compare two $g job descriptions. Identify the skills related to $t.',
    'practice':'Start with $first. Use ${(h*30).round()} minutes for $t${feedback.isEmpty?'':'. Focus on your check-in: $feedback'}.',
    'project':'Create a $g portfolio example demonstrating $t. Document one decision and its outcome.',
    'peer':'Ask a peer to review your work on $t. Record one improvement.'
   }).toList()}};
  }
  await save();
 }
 Future<List<Data>> posts(String topic,[String? message,String? parent,int offset=0])async{
  if(!premium)throw HubError('Premium required');
  if(!demo)return List<Data>.from(await request('network',{'topic':topic,'offset':offset,if(parent!=null)'parent':parent,if(message!=null)'message':message}));
  final entries=List<Data>.from(data[topic]??[{'body':const {'Careers':'What helped you prepare for your first interview?','Projects':'Share one project you want feedback on.','Mentor Q&A':'Which skill would you like to discuss with a mentor?'}[topic],'mine':0}]);
  if(message!=null){entries.insert(0,{'body':message,'mine':1});data[topic]=entries;await save();}
  return entries;
 }
}
