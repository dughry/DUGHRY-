part of dughry;
class ProviderProfileEditor extends StatefulWidget {
  final VoidCallback onChanged;
  final String? providerId;
  final bool adminMode;
  const ProviderProfileEditor({super.key, required this.onChanged, this.providerId, this.adminMode = false});
  @override
  State<ProviderProfileEditor> createState() => _ProviderProfileEditorState();
}
class _ProviderProfileEditorState extends State<ProviderProfileEditor> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(), _phone = TextEditingController();
  final _gov = TextEditingController(), _address = TextEditingController();
  final _activity = TextEditingController(), _details = TextEditingController();
  final _picker = ImagePicker();
  Map<String,dynamic>? _record;
  File? _profileImage, _businessImage;
  String? _profilePath, _businessPath, _error;
  bool _loading = true, _saving = false;
  @override void initState() { super.initState(); _load(); }
  @override void dispose() {
    _name.dispose(); _phone.dispose(); _gov.dispose(); _address.dispose();
    _activity.dispose(); _details.dispose(); super.dispose();
  }
  Future<void> _load() async {
    final client = widget.adminMode ? dughryAdminSupabase : dughrySupabase;
    final user = client.auth.currentUser;
    if (user == null) { setState(() { _loading=false; _error='سجّل الدخول أولاً.'; }); return; }
    try {
      var query = client.from('registration_requests')
        .select('id,user_id,role,provider_type,full_name,phone,governorate_ar,address_or_center,primary_detail,secondary_detail,profile_image_path,business_image_path,status');
      final row = widget.providerId != null
          ? await query.eq('id', widget.providerId!).maybeSingle()
          : await query.eq('user_id', user.id).maybeSingle();
      if (row == null) { setState(() { _loading=false; _error='لم نعثر على ملف مقدم الخدمة.'; }); return; }
      _record=Map<String,dynamic>.from(row);
      _name.text=row['full_name']?.toString() ?? '';
      _phone.text=row['phone']?.toString() ?? '';
      _gov.text=row['governorate_ar']?.toString() ?? '';
      _address.text=row['address_or_center']?.toString() ?? '';
      _activity.text=row['primary_detail']?.toString() ?? '';
      _details.text=row['secondary_detail']?.toString() ?? '';
      _profilePath=row['profile_image_path'] as String?;
      _businessPath=row['business_image_path'] as String?;
      setState(() => _loading=false);
    } catch(e) { setState(() { _loading=false; _error='تعذر تحميل البيانات: ' + e.toString(); }); }
  }
  Future<void> _pick(bool business) async {
    try {
      final image=await _picker.pickImage(source:ImageSource.gallery,imageQuality:82,maxWidth:1400,maxHeight:1400);
      if(image!=null && mounted) setState(() { if(business) _businessImage=File(image.path); else _profileImage=File(image.path); });
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر اختيار الصورة: ' + e.toString()))); }
  }
  Future<String?> _upload(File? file,String kind) async {
    if(file==null) return null;
    final userId = (_record?['user_id'] ?? dughrySupabase.auth.currentUser?.id ?? dughryAdminSupabase.auth.currentUser?.id).toString();
    final id=_record!['id'] as String;
    final ext=file.path.toLowerCase().endsWith('.png')?'png':'jpg';
    final path=userId + '/' + id + '/' + kind + '_' + DateTime.now().millisecondsSinceEpoch.toString() + '.' + ext;
    final client = widget.adminMode ? dughryAdminSupabase : dughrySupabase;
    await client.storage.from('provider-profiles').upload(path,file,fileOptions:const FileOptions(upsert:true));
    return path;
  }
  String? _url(String? path) {
    if(path==null || path.isEmpty) return null;
    if(path.startsWith('http')) return path;
    return dughrySupabase.storage.from('provider-profiles').getPublicUrl(path);
  }
  Future<void> _save() async {
    if(!(_formKey.currentState?.validate()??false) || _record==null) return;
    setState(()=>_saving=true);
    try {
      final p=await _upload(_profileImage,'profile'), b=await _upload(_businessImage,'business');
      final values=<String,dynamic>{
        'full_name':_name.text.trim(),'phone':_phone.text.trim(),
        'governorate_ar':_gov.text.trim(),'address_or_center':_address.text.trim(),
        'primary_detail':_activity.text.trim(),'secondary_detail':_details.text.trim(),
      };
      if(p!=null) values['profile_image_path']=p;
      if(b!=null) values['business_image_path']=b;
      final client = widget.adminMode ? dughryAdminSupabase : dughrySupabase;
      final result=await client.from('registration_requests').update(values)
        .eq('id',_record!['id']).select('id');
      if((result as List).isEmpty) throw StateError('لم يتم حفظ التعديلات على الخادم.');
      _profilePath=p??_profilePath; _businessPath=b??_businessPath;
      _profileImage=null; _businessImage=null; widget.onChanged();
      if(mounted) { setState(()=>_saving=false); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم تحديث بياناتك وصورك بنجاح.'))); }
    } catch(e) {
      if(mounted) { setState(()=>_saving=false); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حفظ البيانات: ' + e.toString()))); }
    }
  }
  Widget _imageRow(String title,File? file,String? path,bool business) {
    final url=file==null?_url(path):null;
    ImageProvider? image;
    if(file!=null) image=FileImage(file); else if(url!=null) image=NetworkImage(url);
    return Container(padding:const EdgeInsets.all(9),decoration:BoxDecoration(color:DughryColors.royalNavySurface,borderRadius:BorderRadius.circular(12)),
      child:Row(children:[
        CircleAvatar(backgroundImage:image,child:image==null?Icon(business?Icons.storefront:Icons.person):null),
        const SizedBox(width:10),Expanded(child:Text(title,style:const TextStyle(color:DughryColors.textLight))),
        TextButton(onPressed:_saving?null:()=>_pick(business),child:const Text('تغيير الصورة')),
      ]));
  }
  @override Widget build(BuildContext context) {
    if(_loading) return const Card(child:Padding(padding:EdgeInsets.all(14),child:Center(child:CircularProgressIndicator())));
    if(_error!=null) return Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(_error!)));
    return Card(color:DughryColors.royalNavyCard,child:Padding(padding:const EdgeInsets.all(12),
      child:Form(key:_formKey,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Text('تعديل بياناتي كمقدم خدمة',style:TextStyle(color:DughryColors.goldBright,fontWeight:FontWeight.bold)),
        const SizedBox(height:8),
        _imageRow('الصورة الشخصية',_profileImage,_profilePath,false),
        const SizedBox(height:7),_imageRow('صورة النشاط / المحل / العيادة',_businessImage,_businessPath,true),
        const SizedBox(height:8),
        TextFormField(controller:_name,decoration:const InputDecoration(labelText:'الاسم / اسم النشاط'),validator:(v)=>v==null||v.trim().isEmpty?'اكتب الاسم':null),
        TextFormField(controller:_phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'رقم الهاتف'),validator:(v)=>v==null||v.trim().length<8?'راجع رقم الهاتف':null),
        TextFormField(controller:_gov,decoration:const InputDecoration(labelText:'المحافظة')),
        TextFormField(controller:_address,decoration:const InputDecoration(labelText:'المركز والعنوان التفصيلي')),
        TextFormField(controller:_activity,decoration:const InputDecoration(labelText:'النشاط / التخصص / الخدمة')),
        TextFormField(controller:_details,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'تفاصيل إضافية / نطاق العمل')),
        const SizedBox(height:10),
        FilledButton.icon(onPressed:_saving?null:_save,icon:_saving?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save),
          label:Text(_saving?'جارٍ الحفظ...':'حفظ التعديلات')),
      ]))));
  }
}
