part of dughry;

class TransportDriverStatementPanel extends StatefulWidget {
  const TransportDriverStatementPanel({super.key});
  @override
  State<TransportDriverStatementPanel> createState() => _TransportDriverStatementPanelState();
}
class _TransportDriverStatementPanelState extends State<TransportDriverStatementPanel> {
  bool loading=true, restricted=false;
  String? error, providerId;
  List<Map<String,dynamic>> rows=[], payments=[], rates=[];
  @override void initState(){super.initState();load();}
  Future<void> load() async {
    setState(()=>loading=true);
    try {
      final user=dughrySupabase.auth.currentUser;
      if(user==null) throw StateError('سجّل الدخول أولاً.');
      final p=await dughrySupabase.from('registration_requests').select('id')
        .eq('user_id',user.id).eq('provider_type','transportProvider').eq('status','active')
        .order('created_at',ascending:false).limit(1).maybeSingle();
      if(p==null) throw StateError('لا يوجد حساب سائق نقل معتمد.');
      final id=p['id'] as String;
      final a=await dughrySupabase.from('transport_ride_accounting').select()
        .eq('driver_provider_id',id).order('completed_at',ascending:false).limit(500);
      final b=await dughrySupabase.from('transport_payment_submissions').select()
        .eq('driver_provider_id',id).order('submitted_at',ascending:false).limit(100);
      final rateRows=await dughrySupabase.from('transport_commission_rate_history').select().eq('driver_provider_id',id).order('created_at',ascending:false).limit(30);
      final lock=await dughrySupabase.from('transport_driver_restrictions').select('is_restricted')
        .eq('driver_provider_id',id).maybeSingle();
      if(!mounted)return;
      setState((){providerId=id;rows=(a as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
        payments=(b as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
        rates=(rateRows as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
        restricted=lock?['is_restricted']==true;error=null;loading=false;});
    } catch(e){if(mounted)setState(() { error=e.toString(); loading=false; });}
  }
  Future<void> confirmRate(String id) async {
    try { await dughrySupabase.rpc('confirm_transport_commission_rate',params:{'p_rate_id':id}); await load(); }
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تأكيد النسبة: $e')));}
  }
  double sum(Iterable<Map<String,dynamic>> list,String key)=>list.fold<double>(0,(v,e)=>v+((e[key] as num?)?.toDouble()??0));
  Future<void> submitPayment() async {
    final paid=sum(payments.where((p)=>p['status']=='confirmed'||p['status']=='partially_confirmed').toList(),'amount_confirmed');
    final outstanding=(sum(rows,'commission_amount')-paid).clamp(0,double.infinity).toDouble();
    if(outstanding<=0)return;
    final amount=TextEditingController(text:outstanding.toStringAsFixed(2));
    final reference=TextEditingController(); final note=TextEditingController(); String channel='instapay';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,sd)=>AlertDialog(
      backgroundColor:DughryColors.royalNavyCard,title:const Text('إرسال إثبات التحويل',style:TextStyle(color:DughryColors.goldBright)),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'المبلغ بالجنيه')),
        DropdownButtonFormField<String>(value:channel,decoration:const InputDecoration(labelText:'وسيلة التحويل'),
          items:const [DropdownMenuItem(value:'instapay',child:Text('InstaPay')),DropdownMenuItem(value:'etisalat_cash',child:Text('اتصالات كاش')),DropdownMenuItem(value:'vodafone_cash',child:Text('فودافون كاش')),DropdownMenuItem(value:'other',child:Text('أخرى'))],
          onChanged:(v)=>sd(()=>channel=v??'instapay')),
        TextField(controller:reference,decoration:const InputDecoration(labelText:'رقم العملية (اختياري)')),
        TextField(controller:note,decoration:const InputDecoration(labelText:'ملاحظة (اختياري)')),
        const Text('لن يُعتبر التحويل مستلمًا إلا بعد تأكيد الإدارة.',style:TextStyle(color:DughryColors.textSecondary,fontSize:11))
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إرسال'))]
    )));
    final value=double.tryParse(amount.text.trim());final ref=reference.text.trim();final memo=note.text.trim();
    amount.dispose();reference.dispose();note.dispose();
    if(ok!=true||value==null||value<=0)return;
    try{await dughrySupabase.rpc('submit_transport_payment',params:{'p_amount':value,'p_channel':channel,'p_reference':ref,'p_note':memo});await load();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر إرسال الطلب: $e')));}
  }
  @override Widget build(BuildContext context){
    final total=sum(rows,'commission_amount');
    final paid=sum(payments.where((p)=>p['status']=='confirmed'||p['status']=='partially_confirmed').toList(),'amount_confirmed');
    final today=DateTime.now();final daily=rows.where((r){final d=DateTime.tryParse(r['completed_at']?.toString()??'')?.toLocal();return d!=null&&d.year==today.year&&d.month==today.month&&d.day==today.day;}).toList();
    final weekStart=today.subtract(const Duration(days:7));final weekEnd=today;final weekly=rows.where((r){final d=DateTime.tryParse(r['completed_at']?.toString()??'')?.toLocal();return d!=null&&!d.isBefore(weekStart)&&d.isBefore(weekEnd);}).toList();
    return Directionality(textDirection:TextDirection.rtl,child:Container(padding:const EdgeInsets.all(14),
      decoration:BoxDecoration(color:DughryColors.royalNavyCard,borderRadius:BorderRadius.circular(18)),
      child:loading?const Center(child:CircularProgressIndicator()):error!=null?Column(children:[Text(error!,style:const TextStyle(color:Colors.orangeAccent)),TextButton(onPressed:load,child:const Text('إعادة المحاولة'))]):
      Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[const Expanded(child:Text('كشف حساب السائق',style:TextStyle(color:DughryColors.goldBright,fontSize:18,fontWeight:FontWeight.w900))),IconButton(onPressed:load,icon:const Icon(Icons.refresh,color:DughryColors.goldBright))]),
        if(restricted)const Card(color:Color(0xFF642D2D),child:Padding(padding:EdgeInsets.all(10),child:Text('صلاحيات السواقة موقوفة مؤقتًا. يمكنك مراجعة الكشف وإرسال الدفع، وحسابك كعميل يظل متاحًا.',style:TextStyle(color:Colors.white)))),
        Wrap(spacing:8,runSpacing:8,children:[metric('عمولة اليوم',sum(daily,'commission_amount')),metric('آخر 7 أيام',sum(weekly,'commission_amount')),metric('إجمالي العمولة',total),metric('المسدّد المؤكد',paid),metric('المتبقي',(total-paid).clamp(0,double.infinity).toDouble())]),
        const SizedBox(height:10),const Text('الرحلات المكتملة',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        if(rows.isEmpty)const Text('لا توجد رحلات محتسبة حتى الآن.',style:TextStyle(color:DughryColors.textSecondary)),
        ...rows.map((r)=>Card(color:DughryColors.royalNavySurface,child:ListTile(
          title:Text('مشوار ${rows.indexOf(r)+1} • ${r['passenger_name']??'عميل'}',style:const TextStyle(color:DughryColors.textLight,fontSize:11)),
          subtitle:Text('الأجرة ${r['fare_collected']} ج.م • النسبة ${r['commission_rate']}% • العمولة ${r['commission_amount']} ج.م',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10))))),
        FilledButton.icon(onPressed:(total-paid)>0?submitPayment:null,icon:const Icon(Icons.payments),label:const Text('تم التحويل — إرسال إثبات الدفع')),
        const Text('اتفاق نسبة العمولة',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        if(rates.isEmpty)const Text('لا توجد نسبة مقترحة حاليًا.',style:TextStyle(color:DughryColors.textSecondary)),
        ...rates.map((r)=>Card(color:DughryColors.royalNavySurface,child:ListTile(
          title:Text('النسبة المقترحة: ${r['rate_percent']}%',style:const TextStyle(color:DughryColors.textLight)),
          subtitle:Text(r['agreed_at']==null?'بانتظار موافقتك':'تمت الموافقة • ${r['agreed_at']}',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)),
          trailing:r['agreed_at']==null?FilledButton(onPressed:()=>confirmRate(r['id'].toString()),child:const Text('أوافق')):const Icon(Icons.verified,color:DughryColors.goldBright),
        ))),
        const Text('طلبات الدفع',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        ...payments.map((p)=>ListTile(dense:true,title:Text('${p['amount_submitted']} ج.م • ${p['payment_channel']}',style:const TextStyle(color:DughryColors.textLight)),subtitle:Text('الحالة: ${p['status']} • المؤكد: ${p['amount_confirmed']} ج.م',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10))))
      ])));
  }
  Widget metric(String label,double v)=>Container(width:140,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:DughryColors.royalNavySurface,borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)),Text('${v.toStringAsFixed(2)} ج.م',style:const TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.w900))]));
}

class TransportAdminManagementPanel extends StatefulWidget {
  const TransportAdminManagementPanel({super.key});
  @override State<TransportAdminManagementPanel> createState()=>_TransportAdminManagementPanelState();
}
class _TransportAdminManagementPanelState extends State<TransportAdminManagementPanel>{
  bool loading=true;String? error;List<Map<String,dynamic>> drivers=[],rides=[],payments=[],rates=[],rideDetails=[],closes=[],closeLines=[];
  @override void initState(){super.initState();load();}
  Future<void> load() async{
    setState(()=>loading=true);
    try{
      final c=dughryAdminSupabase;
      final a=await c.from('registration_requests').select('id,user_id,full_name,phone,governorate_ar,status').eq('provider_type','transportProvider').eq('status','active').order('created_at',ascending:false).limit(200);
      final b=await c.from('transport_ride_accounting').select().order('completed_at',ascending:false).limit(1000);
      final detailRows=await c.from('transport_rides').select('id,passenger_name,passenger_phone,pickup_label,destination_label,agreed_fare,proposed_fare,status,assigned_driver_provider_id,created_at,completed_at').order('created_at',ascending:false).limit(500);
      final closeRows=await c.from('transport_period_closes').select().order('closed_at',ascending:false).limit(100);
      final closeLineRows=await c.from('transport_period_close_lines').select().limit(1000);
      final rateRows=await c.from('transport_commission_rate_history').select().order('created_at',ascending:false).limit(500);
      final d=await c.from('transport_payment_submissions').select().order('submitted_at',ascending:false).limit(300);
      if(!mounted)return;setState(() { drivers=(a as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); rides=(b as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); payments=(d as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); rates=(rateRows as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); rideDetails=(detailRows as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); closes=(closeRows as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); closeLines=(closeLineRows as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); error=null; loading=false; });
    }catch(e){if(mounted)setState(() { error=e.toString(); loading=false; });}
  }
  Future<void> closePeriod(String type) async {
    final now=DateTime.now();
    late DateTime start,end;
    end=now;
    if(type=='daily'){
      start=DateTime(now.year,now.month,now.day);
    }else{
      final daysSinceSaturday=(now.weekday+1)%7;
      start=DateTime(now.year,now.month,now.day).subtract(Duration(days:daysSinceSaturday));
    }
    try{
      await dughryAdminSupabase.rpc('admin_close_transport_period',params:{
        'p_period_type':type,
        'p_period_start':start.toUtc().toIso8601String(),
        'p_period_end':end.toUtc().toIso8601String(),
      });
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(type=='daily'?'تم حفظ إقفال اليوم دون تكرار.':'تم حفظ الإقفال الأسبوعي دون تكرار.')));
      await load();
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر إقفال الفترة: $e')));}
  }
  Future<void> rate(Map<String,dynamic> d) async{
    final c=TextEditingController(text:'0');final n=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:DughryColors.royalNavyCard,title:const Text('نسبة متفق عليها',style:TextStyle(color:DughryColors.goldBright)),content:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'النسبة %')),
      TextField(controller:n,decoration:const InputDecoration(labelText:'تفاصيل موافقة السائق')),
      const Text('سيصل الاقتراح إلى كشف السائق، ولن يبدأ تطبيقه إلا بعد موافقته بنفسه.',style:TextStyle(color:DughryColors.textSecondary,fontSize:11))
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إرسال اقتراح للسائق'))]));
    final v=double.tryParse(c.text.trim());final memo=n.text.trim();c.dispose();n.dispose();if(ok!=true||v==null||v<0||v>100)return;
    try{await dughryAdminSupabase.rpc('admin_set_transport_driver_rate',params:{'p_driver_provider_id':d['id'],'p_rate':v,'p_agreed':false,'p_note':memo});await load();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حفظ النسبة: $e')));}
  }
  Future<void> restriction(Map<String,dynamic> d,bool locked) async{
    final n=TextEditingController(text:locked?'تأخر تسوية المستحقات':'تمت مراجعة حالة السائق');
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:DughryColors.royalNavyCard,title:Text(locked?'إيقاف صلاحيات السواقة':'إعادة تفعيل السواقة',style:const TextStyle(color:DughryColors.goldBright)),content:TextField(controller:n,decoration:const InputDecoration(labelText:'السبب')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('تأكيد'))]));
    final memo=n.text;n.dispose();if(ok!=true)return;
    try{await dughryAdminSupabase.rpc('admin_set_transport_driver_restriction',params:{'p_driver_provider_id':d['id'],'p_restricted':locked,'p_reason':memo});await load();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تحديث الحالة: $e')));}
  }
  Future<void> review(Map<String,dynamic> p) async{
    final c=TextEditingController(text:((p['amount_submitted'] as num?)?.toDouble()??0).toStringAsFixed(2));final n=TextEditingController();String action='confirm';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,sd)=>AlertDialog(backgroundColor:DughryColors.royalNavyCard,title:const Text('مراجعة التحويل',style:TextStyle(color:DughryColors.goldBright)),content:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButtonFormField<String>(value:action,items:const [DropdownMenuItem(value:'confirm',child:Text('تأكيد الاستلام')),DropdownMenuItem(value:'partial',child:Text('تأكيد جزئي')),DropdownMenuItem(value:'reject',child:Text('رفض'))],onChanged:(v)=>sd(()=>action=v??'confirm')),
      TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'المبلغ المستلم فعليًا')),
      TextField(controller:n,decoration:const InputDecoration(labelText:'ملاحظة الإدارة'))
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('اعتماد'))])));
    final v=double.tryParse(c.text.trim())??0;final memo=n.text;c.dispose();n.dispose();if(ok!=true)return;
    try{await dughryAdminSupabase.rpc('admin_review_transport_payment',params:{'p_submission_id':p['id'],'p_action':action,'p_confirmed_amount':v,'p_note':memo});await load();}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذرت مراجعة التحويل: $e')));}
  }
  @override Widget build(BuildContext context){
    final total=rides.fold<double>(0,(v,r)=>v+((r['commission_amount'] as num?)?.toDouble()??0));
    return Directionality(textDirection:TextDirection.rtl,child:Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:DughryColors.royalNavyCard,borderRadius:BorderRadius.circular(18)),
      child:loading?const Center(child:CircularProgressIndicator()):error!=null?Column(children:[Text(error!,style:const TextStyle(color:Colors.orangeAccent)),TextButton(onPressed:load,child:const Text('إعادة المحاولة'))]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[const Expanded(child:Text('إدارة النقل والمواصلات',style:TextStyle(color:DughryColors.goldBright,fontSize:18,fontWeight:FontWeight.w900))),IconButton(onPressed:load,icon:const Icon(Icons.refresh,color:DughryColors.goldBright))]),
        Wrap(spacing:8,children:[metric('السائقون',drivers.length.toDouble()),metric('الرحلات المحتسبة',rides.length.toDouble()),metric('إجمالي العمولات',total)]),
        const SizedBox(height:8),
        Wrap(spacing:8,children:[
          OutlinedButton.icon(onPressed:()=>closePeriod('daily'),icon:const Icon(Icons.today),label:const Text('إقفال اليوم')),
          OutlinedButton.icon(onPressed:()=>closePeriod('weekly'),icon:const Icon(Icons.date_range),label:const Text('إقفال الأسبوع')),
        ]),
        const Text('السائقون ونسب الاتفاق',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        ...drivers.map((d){
          final driverRows=rides.where((r)=>r['driver_provider_id']==d['id']).toList();
          final earned=driverRows.fold<double>(0,(v,r)=>v+((r['commission_amount'] as num?)?.toDouble()??0));
          final driverPaid=payments.where((p)=>p['driver_provider_id']==d['id']&&(p['status']=='confirmed'||p['status']=='partially_confirmed')).fold<double>(0,(v,p)=>v+((p['amount_confirmed'] as num?)?.toDouble()??0));
          return Card(color:DughryColors.royalNavySurface,child:ListTile(
            title:Text('${d['full_name']??'سائق'}',style:const TextStyle(color:DughryColors.textLight)),
            subtitle:Text('${d['phone']??''} • ${d['governorate_ar']??''}\nرحلات: ${driverRows.length} • عمولة: ${earned.toStringAsFixed(2)} • مسدّد: ${driverPaid.toStringAsFixed(2)} • متبقّي: ${(earned-driverPaid).clamp(0,double.infinity).toStringAsFixed(2)} ج.م',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)),
            trailing:PopupMenuButton<String>(onSelected:(v){if(v=='rate')rate(d);if(v=='lock')restriction(d,true);if(v=='unlock')restriction(d,false);},itemBuilder:(ctx)=>const [PopupMenuItem(value:'rate',child:Text('إرسال اقتراح نسبة للسائق')),PopupMenuItem(value:'lock',child:Text('إيقاف صلاحيات السواقة')),PopupMenuItem(value:'unlock',child:Text('إعادة تفعيل السواقة'))])
          ));
        }),
        const Text('الرحلات ومتابعة حالتها',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        ...rideDetails.take(150).map((r)=>ListTile(dense:true,
          title:Text('${r['passenger_name']??'عميل'} • ${r['status']}',style:const TextStyle(color:DughryColors.textLight,fontSize:11)),
          subtitle:Text('${r['pickup_label']} ← ${r['destination_label']} • الأجرة ${r['agreed_fare']??r['proposed_fare']} ج.م\nرقم الرحلة ${r['id']} • السائق ${r['assigned_driver_provider_id']??'لم يُعيّن'}',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)))),
        const Text('أرشيف الإقفالات اليومية والأسبوعية',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        ...closes.map((c)=>Card(color:DughryColors.royalNavySurface,child:ExpansionTile(
          title:Text(c['period_type']=='daily'?'إقفال يومي':'إقفال أسبوعي',style:const TextStyle(color:DughryColors.textLight)),
          subtitle:Text('${c['period_start']} إلى ${c['period_end']}',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)),
          children:closeLines.where((l)=>l['close_id']==c['id']).map((l)=>ListTile(dense:true,title:Text('السائق ${l['driver_provider_id']} • ${l['rides_count']} رحلة',style:const TextStyle(color:DughryColors.textLight,fontSize:10)),subtitle:Text('عمولة ${l['commission_total']} • مدفوع ${l['paid_total']} • متبقّي ${l['outstanding_total']} ج.م',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)))).toList(),
        ))),
        const Text('سجل نسب العمولة والاتفاقات',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        ...rates.map((r)=>ListTile(dense:true,title:Text('السائق ${r['driver_provider_id']} • ${r['rate_percent']}%',style:const TextStyle(color:DughryColors.textLight,fontSize:11)),subtitle:Text(r['agreed_at']==null?'اقتراح بانتظار موافقة السائق':'موافق عليه • ${r['agreed_at']}',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)))),
        const Text('طلبات التحويل',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        ...payments.map((p)=>Card(color:DughryColors.royalNavySurface,child:ListTile(title:Text('${p['amount_submitted']} ج.م • ${p['payment_channel']}',style:const TextStyle(color:DughryColors.textLight)),subtitle:Text('${p['status']} • السائق ${p['driver_provider_id']}',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)),trailing:p['status']=='pending'?IconButton(onPressed:()=>review(p),icon:const Icon(Icons.fact_check,color:DughryColors.goldBright)):null))),
        const Text('كشف الرحلات والعمولات',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        ...rides.take(150).map((r)=>ListTile(dense:true,title:Text('${r['passenger_name']} • ${r['fare_collected']} ج.م',style:const TextStyle(color:DughryColors.textLight,fontSize:11)),subtitle:Text('عمولة ${r['commission_amount']} ج.م • ${r['commission_rate']}%',style:const TextStyle(color:DughryColors.textSecondary,fontSize:10))))
      ])));
  }
  Widget metric(String label,double v)=>Container(width:130,padding:const EdgeInsets.all(9),decoration:BoxDecoration(color:DughryColors.royalNavySurface,borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(label,style:const TextStyle(color:DughryColors.textSecondary,fontSize:10)),Text(v.toStringAsFixed(v%1==0?0:2),style:const TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.w900))]));
}
