import '../growth/campus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/growth.dart';

class Operations extends StatefulWidget {
  final Future<Data> Function(String,[Data]) request;
  const Operations(this.request,{super.key});
  @override
  State<Operations> createState()=>_OperationsState();
}

class _OperationsState extends State<Operations>{
  int window=15;
  late Future<Data> result;
  Future<Data> read()=>widget.request('operations',{'minutes':window});
  @override
  void initState(){super.initState();result=read();}
  void reload(int minutes)=>setState((){window=minutes;result=read();});
  String time(String value)=>DateFormat('d MMM, HH:mm').format(DateTime.parse(value).toLocal());
  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Operations'),actions:[
      IconButton(tooltip:'Refresh metrics',onPressed:()=>reload(window),icon:const Icon(Icons.refresh))]),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:740),
      child:ListView(padding:const EdgeInsets.all(16),children:[
        ListTile(title:const Text('Manage campuses'),leading:const Icon(Icons.school_rounded),
          onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>Campus((args)=>widget.request('campus',args),admin:true)))),
        SegmentedButton<int>(segments:const [ButtonSegment(value:15,label:Text('15 minutes')),ButtonSegment(value:1440,label:Text('24 hours'))],selected:{window},onSelectionChanged:(v)=>reload(v.first)),
        const SizedBox(height:18),
        FutureBuilder<Data>(future:result,builder:(c,s){
          if(s.connectionState!=ConnectionState.done)return const LinearProgressIndicator();
          if(s.hasError||!s.hasData)return OutlinedButton(onPressed:()=>reload(window),child:const Text('Metrics unavailable · Retry'));
          final d=s.data!;
          final rows=List<Data>.from(d['services']);
          final total=rows.fold<int>(0,(n,r)=>n+(r['requests'] as int));
          final failures=rows.fold<int>(0,(n,r)=>n+(r['errors'] as int));
          return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:const Color(0xff242054),borderRadius:BorderRadius.circular(22)),
             child:DefaultTextStyle(style:const TextStyle(color:Colors.white),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('SUPABASE    /    ${time(d["at"])}'),
              const SizedBox(height:16),
              Text(total==0?'No traffic recorded':'$total requests',style:const TextStyle(fontWeight:FontWeight.w700,fontSize:27)),
              if(total>0)Text('$failures server errors · ${(100*failures/total).toStringAsFixed(1)}%'),
              const Divider(height:28,color:Colors.white30),
              Text('Database · ${(d["bytes"]/1048576).toStringAsFixed(1)} MiB'),
              Text('${d["connections"]} database connections now'),
             ]))),
            const SizedBox(height:16),
            if(failures>0)Text('Review services with 5xx responses',style:TextStyle(color:Theme.of(c).colorScheme.error,fontWeight:FontWeight.bold)),
            if (d.containsKey('prepaid'))
              Card(child: Padding(padding: const EdgeInsets.all(16), child:
                d['prepaid'] is Data
                  ? _Sales(d['prepaid'])
                  : const Text('Purchase statistics unavailable'))),
            for(final r in rows)Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(children:[Expanded(child:Text(r['service'],style:Theme.of(c).textTheme.titleMedium)),if(r['errors']>0)Icon(Icons.warning_amber_rounded,color:Theme.of(c).colorScheme.error)]),
              Text('${r["requests"]} requests · ${r["errors"]} server errors'),
              Text('${r["limited"]} rate limited · ${r["rejected"]} other 4xx'),
              Text('${r["average"]} ms average · ${r["peak"]} ms peak'),
              if(r['service']=='AI generation')Text('Reported tokens · ${r["inputs"]} in / ${r["outputs"]} out'),
              Text('Last seen · ${time(r["latest"])}',style:Theme.of(c).textTheme.bodySmall)
            ]))),
            const Text('Only services with recorded traffic appear. Missing data can mean inactivity or a reporting failure. Video access measures server requests, not call quality.'),
          ]);
        })
      ]))));
}

class _Sales extends StatelessWidget {
  const _Sales(this.summary);
  final Data summary;
  @override
  Widget build(BuildContext context) {
    final play = summary['play'] as int;
    final web = summary['web'] as int;
    String percent(int n,int total)=>total==0?'—':'${(100*n/total).toStringAsFixed(1)}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if(summary['weekly']!=null)...[
          Text('Weekly learning activity',style:Theme.of(context).textTheme.titleMedium),
          Text('${summary["weekly"]} active · ${summary["previous"]} last week'),
          Text('${summary["returning"]} returned · ${percent(summary["returning"],summary["previous"])} retention'),
          const Text('Practice days in the last 7 days compared with the previous 7.'),
          const Divider(),
          Text('First purchase · 30 days',style:Theme.of(context).textTheme.titleMedium),
          Text('${summary["converted"]} of ${summary["eligible"]} learners · ${percent(summary["converted"],summary["eligible"])}'),
          const Text('First receipt on or after the first practice day in this window. Earlier buyers excluded. Days use India time.'),
          const Divider(),
        ],
        Text('Prepaid purchases · Last 30 days',
            style: Theme.of(context).textTheme.titleMedium),
        Text('₹${(play + web) * 499} at list price',
            style: Theme.of(context).textTheme.headlineSmall),
        Text('Google Play $play · Web $web · ${summary["members"]} linked buyers'),
        const Text('Estimate at ₹499 per receipt. Excludes adjustments for refunds, fees, taxes and discounts.'),
      ],
    );
  }
}
