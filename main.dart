import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main()=>runApp(const MyApp());
class MyApp extends StatelessWidget{const MyApp({super.key});@override Widget build(BuildContext c)=>MaterialApp(debugShowCheckedModeBanner:false,theme:ThemeData(useMaterial3:true,colorSchemeSeed:Colors.blue),home:const HomePage());}
class Product{String name,barcode;int price;Product(this.name,this.price,[this.barcode='']);Map toJson()=>{'name':name,'price':price,'barcode':barcode};factory Product.fromJson(Map j)=>Product(j['name'],j['price'],j['barcode']??'');}
class Invoice{String no,customer,date,notes;int total,debt;List items;Invoice(this.no,this.customer,this.date,this.total,this.debt,this.items,this.notes);Map toJson()=>{'no':no,'customer':customer,'date':date,'total':total,'debt':debt,'items':items,'notes':notes};factory Invoice.fromJson(Map j)=>Invoice(j['no'],j['customer'],j['date'],j['total'],j['debt']??0,j['items'],j['notes']??'');}

class HomePage extends StatefulWidget{const HomePage({super.key});@override State<HomePage> createState()=>_S();}
class _S extends State<HomePage>{
int tab=0,counter=1;List<Product> products=[];List<Invoice> history=[];List<Map> cart=[];
String shop='Toko Saya',watermark='LUNAS',logoPath='',wmPath='',invoiceFormat='INV-{no}',templateStyle='Modern',wmPosition='Diagonal';
Color template=Colors.blue,textColor=Colors.black,wmColor=Colors.grey;
  Color get templateTextColor=>textColor;
double wmOpacity=0.15,textBold=600,wmSize=48,wmRotation=-30;
List<Offset?> signature=[];
  String address='',phone='',email='',website='',shipTo='',bank='',accountNo='',accountName='',signer='',signerTitle='';
final customerCtrl=TextEditingController(),payCtrl=TextEditingController(),notesCtrl=TextEditingController();
final rupiah=NumberFormat.currency(locale:'id_ID',symbol:'Rp ',decimalDigits:0);
final templates=['Modern','Klasik','Minimalis','Elegan Emas','Biru Corporate','Hijau Fresh','Merah Promo','Gelap Premium','Pastel','Garis Tabel','Struk 58mm','Struk 80mm'];
int sub(Map i)=>(i['price']as int)*(i['qty']as int);
int disc(Map i)=>(sub(i)*((i['discount']??0)as num)/100).round();
int get total=>cart.fold(0,(a,b)=>a+sub(b)-disc(b));
int get pay=>int.tryParse(payCtrl.text)??0;
int get debt=>total>pay?total-pay:0;
FontWeight get fw=>FontWeight.values[((textBold/100).round()-1).clamp(0,8)];
bool get isStruk=>templateStyle.contains('Struk');
String get nextNo=>invoiceFormat.replaceAll('{no}',counter.toString().padLeft(3,'0')).replaceAll('{tahun}',DateTime.now().year.toString()).replaceAll('{bulan}',DateTime.now().month.toString().padLeft(2,'0'));

Color get headerColor{
switch(templateStyle){
case 'Elegan Emas':return const Color(0xFFB8860B);
case 'Biru Corporate':return const Color(0xFF0D47A1);
case 'Hijau Fresh':return const Color(0xFF2E7D32);
case 'Merah Promo':return const Color(0xFFC62828);
case 'Gelap Premium':return Colors.black;
case 'Pastel':return const Color(0xFFF8BBD0);
default:return template;
}}
Color get headerText=>templateStyle=='Pastel'?Colors.black:Colors.white;

@override void initState(){super.initState();load();}
Future load()async{final p=await SharedPreferences.getInstance();setState((){
shop=p.getString('shop')??shop;watermark=p.getString('wm')??watermark;logoPath=p.getString('logo')??'';wmPath=p.getString('wmPath')??'';
invoiceFormat=p.getString('invoiceFormat')??invoiceFormat;templateStyle=p.getString('templateStyle')??templateStyle;wmPosition=p.getString('wmPosition')??wmPosition;counter=p.getInt('counter')??1;
  address=p.getString('address')??'';phone=p.getString('phone')??'';email=p.getString('email')??'';website=p.getString('website')??'';shipTo=p.getString('shipTo')??'';bank=p.getString('bank')??'';accountNo=p.getString('accountNo')??'';accountName=p.getString('accountName')??'';signer=p.getString('signer')??'';signerTitle=p.getString('signerTitle')??'';
wmOpacity=p.getDouble('wmOpacity')??0.15;textBold=p.getDouble('textBold')??600;wmSize=p.getDouble('wmSize')??48;wmRotation=p.getDouble('wmRotation')??-30;
template=Color(p.getInt('template')??Colors.blue.value);textColor=Color(p.getInt('textColor')??Colors.black.value);wmColor=Color(p.getInt('wmColor')??Colors.grey.value);
products=(jsonDecode(p.getString('products')??'[]')as List).map((e)=>Product.fromJson(e)).toList();
history=(jsonDecode(p.getString('history')??'[]')as List).map((e)=>Invoice.fromJson(e)).toList();});}
Future save()async{final p=await SharedPreferences.getInstance();
await p.setString('shop',shop);await p.setString('wm',watermark);await p.setString('logo',logoPath);await p.setString('wmPath',wmPath);
await p.setString('invoiceFormat',invoiceFormat);await p.setString('templateStyle',templateStyle);await p.setString('wmPosition',wmPosition);await p.setInt('counter',counter);
                   await p.setString('address',address);await p.setString('phone',phone);await p.setString('email',email);await p.setString('website',website);await p.setString('shipTo',shipTo);await p.setString('bank',bank);await p.setString('accountNo',accountNo);await p.setString('accountName',accountName);await p.setString('signer',signer);await p.setString('signerTitle',signerTitle);
await p.setDouble('wmOpacity',wmOpacity);await p.setDouble('textBold',textBold);await p.setDouble('wmSize',wmSize);await p.setDouble('wmRotation',wmRotation);
await p.setInt('template',template.value);await p.setInt('textColor',textColor.value);await p.setInt('wmColor',wmColor.value);
await p.setString('products',jsonEncode(products.map((e)=>e.toJson()).toList()));
await p.setString('history',jsonEncode(history.map((e)=>e.toJson()).toList()));}

void addToCart(Product p){final i=cart.indexWhere((e)=>e['name']==p.name);setState(()=>i>=0?cart[i]['qty']++:cart.add({'name':p.name,'price':p.price,'qty':1,'discount':0}));}
Future pick(bool isLogo)async{final img=await ImagePicker().pickImage(source:ImageSource.gallery);if(img!=null){setState(()=>isLogo?logoPath=img.path:wmPath=img.path);save();}}
Future scanBarcode({bool forProduct=false,TextEditingController? target})async{
final code=await Navigator.push<String>(context,MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const Text('Scan Barcode')),body:MobileScanner(onDetect:(capture){final v=capture.barcodes.firstOrNull?.rawValue;if(v!=null)Navigator.pop(context,v);}))));
if(code==null)return;if(forProduct&&target!=null){target.text=code;return;}
final p=products.where((e)=>e.barcode==code).firstOrNull;
if(p!=null)addToCart(p);else if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Barcode $code belum ada')));}

String invoiceText(String no){var s='*$shop*\nFAKTUR $no\nPelanggan: ${customerCtrl.text}\n---\n';
for(var i in cart)s+='${i['name']} x${i['qty']} diskon ${i['discount']}% = ${rupiah.format(sub(i)-disc(i))}\n';
s+='---\nTotal: ${rupiah.format(total)}\nBayar: ${rupiah.format(pay)}\nHutang: ${rupiah.format(debt)}';
if(notesCtrl.text.isNotEmpty)s+='\nCatatan: ${notesCtrl.text}';return '$s\nTerima kasih!';}
Future<String> saveInvoice()async{final no=nextNo;counter++;history.insert(0,Invoice(no,customerCtrl.text,DateFormat('dd/MM/yyyy').format(DateTime.now()),total,debt,List.from(cart),notesCtrl.text));await save();return no;}
Future checkoutWA()async{final no=await saveInvoice();await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(invoiceText(no))}'),mode:LaunchMode.externalApplication);clearTx();}
void clearTx()=>setState((){cart.clear();payCtrl.clear();customerCtrl.clear();notesCtrl.clear();signature=[];});

Widget watermarkWidget(){
Widget one;
if(wmPath.isNotEmpty){one=Image.file(File(wmPath),width:wmSize*5);}
else{one=Text(watermark,style:TextStyle(fontSize:wmSize,fontWeight:FontWeight.w900,color:wmColor),textAlign:TextAlign.center);}
one=Opacity(opacity:wmOpacity,child:Transform.rotate(angle:wmRotation*pi/180,child:one));
if(wmPosition=='Berulang'){
return Positioned.fill(child:Wrap(spacing:30,runSpacing:40,children:List.generate(12,(_)=>SizedBox(width:150,child:one))));
}
Alignment a=Alignment.center;
if(wmPosition=='Atas')a=Alignment.topCenter;
if(wmPosition=='Bawah')a=Alignment.bottomCenter;
return Positioned.fill(child:Align(alignment:a,child:one));
}

Future makePdf({bool report=false})async{
final doc=pw.Document();pw.MemoryImage? logo,wmImg;
if(logoPath.isNotEmpty&&File(logoPath).existsSync())logo=pw.MemoryImage(File(logoPath).readAsBytesSync());
if(wmPath.isNotEmpty&&File(wmPath).existsSync())wmImg=pw.MemoryImage(File(wmPath).readAsBytesSync());
final tc=PdfColor.fromInt(textColor.value);final hc=PdfColor.fromInt(headerColor.value);final wc=PdfColor.fromInt(wmColor.value);
final format=templateStyle=='Struk 58mm'?PdfPageFormat.roll57:templateStyle=='Struk 80mm'?PdfPageFormat.roll80:PdfPageFormat.a4;
pw.Widget wmPdf(){
pw.Widget one=wmImg!=null?pw.Image(wmImg,width:wmSize*6):pw.Text(watermark,style:pw.TextStyle(fontSize:wmSize+12,fontWeight:pw.FontWeight.bold,color:wc));
one=pw.Opacity(opacity:wmOpacity,child:pw.Transform.rotate(angle:wmRotation*pi/180,child:one));
if(wmPosition=='Berulang')return pw.Positioned.fill(child:pw.Wrap(spacing:40,runSpacing:60,children:List.generate(9,(_)=>pw.SizedBox(width:180,child:one))));
var a=pw.Alignment.center;if(wmPosition=='Atas')a=pw.Alignment.topCenter;if(wmPosition=='Bawah')a=pw.Alignment.bottomCenter;
return pw.Positioned.fill(child:pw.Align(alignment:a,child:one));
}
doc.addPage(pw.Page(pageFormat:format,build:(c)=>pw.Stack(children:[
if(!isStruk)wmPdf(),
pw.Column(crossAxisAlignment:isStruk?pw.CrossAxisAlignment.center:pw.CrossAxisAlignment.start,children:[
pw.Container(color:isStruk?null:hc,width:double.infinity,padding:const pw.EdgeInsets.all(10),
child:pw.Row(children:[if(logo!=null)pw.Image(logo,width:isStruk?35:55,height:isStruk?35:55),pw.SizedBox(width:8),
pw.Text(shop,style:pw.TextStyle(fontSize:isStruk?14:22,fontWeight:pw.FontWeight.bold,color:isStruk?tc:PdfColor.fromInt(headerText.value)))])),
  if(address.isNotEmpty)pw.Text(address,style:pw.TextStyle(color:tc,fontSize:9)),
if(phone.isNotEmpty||email.isNotEmpty)pw.Text([phone,email].where((e)=>e.isNotEmpty).join(' | '),style:pw.TextStyle(color:tc,fontSize:9)),
if(website.isNotEmpty)pw.Text(website,style:pw.TextStyle(color:tc,fontSize:9)),
pw.Text(report?'LAPORAN PENJUALAN':'FAKTUR $nextNo  Template: $templateStyle',style:pw.TextStyle(color:tc)),pw.Divider(color:hc),
if(!report)...[
pw.Text('Pelanggan: ${customerCtrl.text}',style:pw.TextStyle(color:tc,fontSize:isStruk?9:12)),
  if(shipTo.isNotEmpty)pw.Text('Dikirim ke: $shipTo',style:pw.TextStyle(color:tc,fontSize:9)),
...cart.map((i)=>pw.Container(decoration:templateStyle=='Garis Tabel'?const pw.BoxDecoration(border:pw.Border(bottom:pw.BorderSide(width:0.5))):null,
child:pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[pw.Text('${i['name']} x${i['qty']} -${i['discount']}%',style:pw.TextStyle(color:tc,fontSize:isStruk?9:12)),pw.Text(rupiah.format(sub(i)-disc(i)),style:pw.TextStyle(color:tc,fontSize:isStruk?9:12))]))),
pw.Divider(color:hc),pw.Text('Total ${rupiah.format(total)} Bayar ${rupiah.format(pay)} Hutang ${rupiah.format(debt)}',style:pw.TextStyle(color:tc,fontWeight:pw.FontWeight.bold,fontSize:isStruk?9:12)),
if(notesCtrl.text.isNotEmpty)pw.Text('Catatan: ${notesCtrl.text}',style:pw.TextStyle(color:tc,fontSize:isStruk?9:12)),
  if(bank.isNotEmpty||accountNo.isNotEmpty)pw.Text('Pembayaran: $bank $accountNo a.n. $accountName',style:pw.TextStyle(color:tc,fontSize:9)),
pw.SizedBox(height:16),pw.Text('Tanda tangan:',style:pw.TextStyle(color:tc)),
pw.Container(width:150,height:60,child:pw.CustomPaint(painter:(canvas,size){canvas.setStrokeColor(tc);canvas.setLineWidth(1.5);
for(int i=0;i<signature.length-1;i++){final a=signature[i],b=signature[i+1];if(a!=null&&b!=null){canvas.moveTo(a.dx*size.x/300,size.y-a.dy*size.y/150);canvas.lineTo(b.dx*size.x/300,size.y-b.dy*size.y/150);canvas.strokePath();}}})),
pw.Text(shop,style:pw.TextStyle(color:tc))],
  if(!report&&signer.isNotEmpty)pw.Text(signer,style:pw.TextStyle(color:tc,fontWeight:pw.FontWeight.bold)),
if(!report&&signerTitle.isNotEmpty)pw.Text(signerTitle,style:pw.TextStyle(color:tc,fontSize:9)),
if(report)...history.map((e)=>pw.Text('${e.date} ${e.no} ${e.customer} ${rupiah.format(e.total)} hutang ${rupiah.format(e.debt)} ${e.notes}',style:pw.TextStyle(color:tc))),
])])));
await Printing.sharePdf(bytes:await doc.save(),filename:report?'laporan.pdf':'faktur.pdf');}

@override Widget build(BuildContext c){final pages=[kasir(),produk(),riwayat(),hutangPage(),setting()];
return Scaffold(appBar:AppBar(title:Text(shop),backgroundColor:headerColor,foregroundColor:headerText),body:pages[tab],
bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(i)=>setState(()=>tab=i),destinations:const[
NavigationDestination(icon:Icon(Icons.point_of_sale),label:'Kasir'),NavigationDestination(icon:Icon(Icons.inventory),label:'Produk'),
NavigationDestination(icon:Icon(Icons.receipt_long),label:'Riwayat'),NavigationDestination(icon:Icon(Icons.money_off),label:'Hutang'),
NavigationDestination(icon:Icon(Icons.settings),label:'Template')]));}

Widget kasir()=>ListView(padding:const EdgeInsets.all(16),children:[
Text('No Faktur: $nextNo  |  Template: $templateStyle',style:const TextStyle(fontWeight:FontWeight.bold)),
TextField(controller:customerCtrl,decoration:const InputDecoration(labelText:'Nama Pelanggan',border:OutlineInputBorder())),const SizedBox(height:12),
  TextFormField(initialValue:shipTo,decoration:const InputDecoration(labelText:'Dikirim ke (nama/alamat)'),onChanged:(v){shipTo=v;save();setState((){});}),
ElevatedButton.icon(onPressed:()=>scanBarcode(),icon:const Icon(Icons.qr_code_scanner),label:const Text('Scan Barcode Produk')),const SizedBox(height:8),
Wrap(spacing:8,children:products.map((p)=>ActionChip(label:Text('${p.name}\n${rupiah.format(p.price)}'),onPressed:()=>addToCart(p))).toList()),
const Divider(height:32),
...cart.asMap().entries.map((e){final i=e.value;return ListTile(title:Text(i['name']),subtitle:Text('${rupiah.format(i['price'])} x${i['qty']} diskon ${i['discount']}%'),trailing:Text(rupiah.format(sub(i)-disc(i))),onTap:()=>editDiscount(e.key));}),
Text('Total: ${rupiah.format(total)}',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
TextField(controller:payCtrl,keyboardType:TextInputType.number,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Uang Bayar')),
Text(debt>0?'Hutang: ${rupiah.format(debt)}':'Kembalian: ${rupiah.format(pay-total)}',style:TextStyle(color:debt>0?Colors.red:Colors.green,fontWeight:FontWeight.bold)),
TextField(controller:notesCtrl,maxLines:2,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Catatan Pembelian')),
const SizedBox(height:12),OutlinedButton.icon(onPressed:signDialog,icon:const Icon(Icons.draw),label:Text(signature.isEmpty?'Tambah Tanda Tangan':'Ubah Tanda Tangan')),
const SizedBox(height:16),preview(),const SizedBox(height:16),
ElevatedButton.icon(onPressed:cart.isEmpty?null:checkoutWA,icon:const Icon(Icons.chat),label:const Text('Simpan & Kirim WhatsApp')),
OutlinedButton.icon(onPressed:cart.isEmpty?null:()async{await makePdf();await saveInvoice();clearTx();},icon:const Icon(Icons.picture_as_pdf),label:const Text('Simpan & Buat PDF'))]);

void signDialog(){List<Offset?> temp=List.from(signature);
showDialog(context:context,builder:(_)=>StatefulBuilder(builder:(c,setS)=>AlertDialog(title:const Text('Tanda Tangan'),
content:Container(width:300,height:150,decoration:BoxDecoration(border:Border.all(color:Colors.grey)),
child:GestureDetector(onPanUpdate:(d)=>setS(()=>temp.add(d.localPosition)),onPanEnd:(_)=>setS(()=>temp.add(null)),child:CustomPaint(painter:SigPainter(temp),size:const Size(300,150)))),
actions:[TextButton(onPressed:()=>setS(()=>temp=[]),child:const Text('Hapus')),TextButton(onPressed:(){setState(()=>signature=temp);Navigator.pop(context);},child:const Text('Simpan'))])));}
void editDiscount(int idx){final ctrl=TextEditingController(text:'${cart[idx]['discount']}');
showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Diskon ${cart[idx]['name']} (%)'),content:TextField(controller:ctrl,keyboardType:TextInputType.number),
actions:[TextButton(onPressed:(){setState(()=>cart[idx]['discount']=num.tryParse(ctrl.text)??0);Navigator.pop(context);},child:const Text('Simpan')),
TextButton(onPressed:(){setState(()=>cart.removeAt(idx));Navigator.pop(context);},child:const Text('Hapus'))]));}

Widget preview(){
final width=templateStyle=='Struk 58mm'?220.0:templateStyle=='Struk 80mm'?300.0:null;
return Center(child:SizedBox(width:width,child:Card(
color:templateStyle=='Gelap Premium'?Colors.grey[900]:templateStyle=='Pastel'?const Color(0xFFFFF1F5):Colors.white,
shape:templateStyle=='Klasik'||templateStyle=='Garis Tabel'?RoundedRectangleBorder(borderRadius:BorderRadius.zero,side:BorderSide(color:headerColor,width:2)):null,
elevation:templateStyle=='Minimalis'?0:3,
child:ClipRect(child:Stack(children:[
if(!isStruk)watermarkWidget(),
Padding(padding:EdgeInsets.all(isStruk?10:16),child:Column(crossAxisAlignment:isStruk?CrossAxisAlignment.center:CrossAxisAlignment.start,children:[
Container(color:isStruk?null:headerColor,width:double.infinity,padding:const EdgeInsets.all(10),
child:Row(mainAxisAlignment:isStruk?MainAxisAlignment.center:MainAxisAlignment.start,children:[
if(logoPath.isNotEmpty)Image.file(File(logoPath),width:isStruk?35:50,height:isStruk?35:50),const SizedBox(width:8),
Text(shop,style:TextStyle(fontSize:isStruk?16:20,fontWeight:fw,color:isStruk?textColor:headerText))])),
  if(address.isNotEmpty)Text(address,style:TextStyle(fontSize:11,color:templateTextColor)),
if(phone.isNotEmpty||email.isNotEmpty)Text([phone,email].where((e)=>e.isNotEmpty).join(' | '),style:TextStyle(fontSize:11,color:templateTextColor)),
if(website.isNotEmpty)Text(website,style:TextStyle(fontSize:11,color:templateTextColor)),
Text('FAKTUR $nextNo',style:TextStyle(fontWeight:fw,color:templateStyle=='Gelap Premium'?Colors.white:textColor)),
Text(customerCtrl.text,style:TextStyle(fontWeight:fw,color:templateStyle=='Gelap Premium'?Colors.white:textColor)),Divider(color:headerColor),
  if(shipTo.isNotEmpty)Text('Dikirim ke: $shipTo',style:TextStyle(fontSize:11,color:templateTextColor)),
...cart.map((i)=>Container(decoration:templateStyle=='Garis Tabel'?const BoxDecoration(border:Border(bottom:BorderSide(width:0.5))):null,
child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Expanded(child:Text('${i['name']} x${i['qty']} -${i['discount']}%',style:TextStyle(fontWeight:fw,color:templateStyle=='Gelap Premium'?Colors.white:textColor,fontSize:isStruk?11:14))),
Text(rupiah.format(sub(i)-disc(i)),style:TextStyle(fontWeight:fw,color:templateStyle=='Gelap Premium'?Colors.white:textColor,fontSize:isStruk?11:14))]))),
Divider(color:headerColor),Text('Total ${rupiah.format(total)}',style:TextStyle(fontWeight:fw,color:templateStyle=='Gelap Premium'?Colors.white:textColor)),
if(notesCtrl.text.isNotEmpty)Text('Catatan: ${notesCtrl.text}',style:TextStyle(fontWeight:fw,color:templateStyle=='Gelap Premium'?Colors.white:textColor)),
  if(bank.isNotEmpty||accountNo.isNotEmpty)Text('Pembayaran: $bank $accountNo a.n. $accountName',style:TextStyle(fontSize:11,color:templateTextColor)),
const SizedBox(height:10),Text('Tanda tangan:',style:TextStyle(color:templateStyle=='Gelap Premium'?Colors.white:textColor)),
CustomPaint(painter:SigPainter(signature,color:templateStyle=='Gelap Premium'?Colors.white:Colors.black),size:const Size(150,60)),
Text(shop,style:TextStyle(fontWeight:fw,color:templateStyle=='Gelap Premium'?Colors.white:textColor)),
  if(signer.isNotEmpty)Text(signer,style:TextStyle(fontWeight:FontWeight.bold,color:templateTextColor)),
if(signerTitle.isNotEmpty)Text(signerTitle,style:TextStyle(fontSize:11,color:templateTextColor)),
]))])))));}

Widget produk()=>Column(children:[Expanded(child:ListView.builder(itemCount:products.length,itemBuilder:(_,i)=>ListTile(title:Text(products[i].name),subtitle:Text('${rupiah.format(products[i].price)} ${products[i].barcode}'),trailing:IconButton(icon:const Icon(Icons.delete),onPressed:(){setState(()=>products.removeAt(i));save();})))),
Padding(padding:const EdgeInsets.all(16),child:ElevatedButton(onPressed:addProduct,child:const Text('+ Tambah Produk')))]);
void addProduct(){final n=TextEditingController(),h=TextEditingController(),b=TextEditingController();
showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('Produk Baru'),content:Column(mainAxisSize:MainAxisSize.min,children:[
TextField(controller:n,decoration:const InputDecoration(labelText:'Nama')),TextField(controller:h,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Harga')),
Row(children:[Expanded(child:TextField(controller:b,decoration:const InputDecoration(labelText:'Barcode'))),IconButton(icon:const Icon(Icons.qr_code_scanner),onPressed:()=>scanBarcode(forProduct:true,target:b))])]),
actions:[TextButton(onPressed:(){setState(()=>products.add(Product(n.text,int.parse(h.text),b.text)));save();Navigator.pop(context);},child:const Text('Simpan'))]));}
Widget riwayat(){final today=DateFormat('dd/MM/yyyy').format(DateTime.now());final omzet=history.where((e)=>e.date==today).fold(0,(a,b)=>a+b.total);
return ListView(padding:const EdgeInsets.all(16),children:[Card(child:ListTile(title:const Text('Omzet Hari Ini'),subtitle:Text(rupiah.format(omzet),style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)))),
ElevatedButton.icon(onPressed:()=>makePdf(report:true),icon:const Icon(Icons.picture_as_pdf),label:const Text('Laporan PDF Lengkap')),
...history.map((e)=>ListTile(title:Text('${e.no} - ${e.customer}'),subtitle:Text('${e.date} hutang ${rupiah.format(e.debt)}\n${e.notes}'),trailing:Text(rupiah.format(e.total))))]);}
Widget hutangPage(){final list=history.where((e)=>e.debt>0).toList();
return ListView(padding:const EdgeInsets.all(16),children:[Text('Total Hutang: ${rupiah.format(list.fold(0,(a,b)=>a+b.debt))}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:Colors.red)),
...list.map((e)=>ListTile(title:Text(e.customer.isEmpty?'(tanpa nama)':e.customer),subtitle:Text('${e.no} ${e.date}'),trailing:ElevatedButton(onPressed:(){setState(()=>e.debt=0);save();},child:Text('Lunas ${rupiah.format(e.debt)}'))))]);}
Widget setting()=>ListView(padding:const EdgeInsets.all(16),children:[
TextFormField(initialValue:shop,decoration:const InputDecoration(labelText:'Nama Toko'),onChanged:(v){shop=v;save();setState((){});}),
  TextFormField(initialValue:address,decoration:const InputDecoration(labelText:'Alamat Toko'),onChanged:(v){address=v;save();setState((){});}),
TextFormField(initialValue:phone,decoration:const InputDecoration(labelText:'No HP / WA'),onChanged:(v){phone=v;save();setState((){});}),
TextFormField(initialValue:email,decoration:const InputDecoration(labelText:'Email'),onChanged:(v){email=v;save();setState((){});}),
TextFormField(initialValue:website,decoration:const InputDecoration(labelText:'Website'),onChanged:(v){website=v;save();setState((){});}),
TextFormField(initialValue:bank,decoration:const InputDecoration(labelText:'Nama Bank'),onChanged:(v){bank=v;save();setState((){});}),
TextFormField(initialValue:accountNo,decoration:const InputDecoration(labelText:'Nomor Rekening'),onChanged:(v){accountNo=v;save();setState((){});}),
TextFormField(initialValue:accountName,decoration:const InputDecoration(labelText:'Nama Rekening'),onChanged:(v){accountName=v;save();setState((){});}),
TextFormField(initialValue:signer,decoration:const InputDecoration(labelText:'Nama Penandatangan'),onChanged:(v){signer=v;save();setState((){});}),
TextFormField(initialValue:signerTitle,decoration:const InputDecoration(labelText:'Jabatan Penandatangan'),onChanged:(v){signerTitle=v;save();setState((){});}),
TextFormField(initialValue:invoiceFormat,decoration:const InputDecoration(labelText:'Format Nomor Faktur',helperText:'{no} {bulan} {tahun}'),onChanged:(v){invoiceFormat=v;save();setState((){});}),
Text('Contoh: $nextNo'),
TextFormField(initialValue:'$counter',keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Nomor Urut Berikutnya'),onChanged:(v){counter=int.tryParse(v)??1;save();setState((){});}),
const SizedBox(height:16),const Text('Template Faktur (12 Pilihan)',style:TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
Wrap(spacing:8,runSpacing:8,children:templates.map((t)=>ChoiceChip(label:Text(t),selected:templateStyle==t,onSelected:(_){setState(()=>templateStyle=t);save();})).toList()),
const Divider(height:32),const Text('Atur Watermark Sendiri',style:TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
TextFormField(initialValue:watermark,decoration:const InputDecoration(labelText:'Tulisan Watermark'),onChanged:(v){watermark=v;save();setState((){});}),
ElevatedButton.icon(onPressed:()=>pick(false),icon:const Icon(Icons.water_drop),label:const Text('Upload Gambar Watermark')),
if(wmPath.isNotEmpty)TextButton(onPressed:(){setState(()=>wmPath='');save();},child:const Text('Hapus Gambar, Pakai Tulisan')),
const Text('Posisi Watermark'),
Wrap(spacing:8,children:['Tengah','Diagonal','Atas','Bawah','Berulang'].map((t)=>ChoiceChip(label:Text(t),selected:wmPosition==t,onSelected:(_){setState(()=>wmPosition=t);save();})).toList()),
Text('Ukuran Watermark: ${wmSize.round()}'),Slider(value:wmSize,min:16,max:90,onChanged:(v){setState(()=>wmSize=v);save();}),
Text('Putaran Watermark: ${wmRotation.round()} derajat'),Slider(value:wmRotation,min:-90,max:90,onChanged:(v){setState(()=>wmRotation=v);save();}),
Text('Transparansi: ${(wmOpacity*100).round()}%'),Slider(value:wmOpacity,min:0.03,max:0.9,onChanged:(v){setState(()=>wmOpacity=v);save();}),
const Text('Warna Watermark Tulisan'),colorRow(wmColor,(c)=>wmColor=c),
const Divider(height:32),
ElevatedButton.icon(onPressed:()=>pick(true),icon:const Icon(Icons.image),label:const Text('Upload Logo Toko')),
Text('Ketebalan Teks: ${textBold.round()}'),Slider(value:textBold,min:300,max:900,divisions:6,onChanged:(v){setState(()=>textBold=v);save();}),
const Text('Warna Template'),colorRow(template,(c)=>template=c),
const Text('Warna Teks'),colorRow(textColor,(c)=>textColor=c),
const SizedBox(height:12),const Text('Pratinjau Langsung:',style:TextStyle(fontWeight:FontWeight.bold)),preview(),
]);
Widget colorRow(Color sel,Function(Color) f)=>Wrap(spacing:8,children:[Colors.blue,Colors.black,Colors.green,Colors.red,Colors.purple,Colors.orange,Colors.brown,Colors.grey,Colors.pink,Colors.teal].map((c)=>GestureDetector(onTap:(){setState(()=>f(c));save();},child:CircleAvatar(backgroundColor:c,child:sel==c?const Icon(Icons.check,color:Colors.white):null))).toList());
}
class SigPainter extends CustomPainter{final List<Offset?> points;final Color color;SigPainter(this.points,{this.color=Colors.black});
@override void paint(Canvas canvas,Size size){final paint=Paint()..color=color..strokeWidth=2..strokeCap=StrokeCap.round;final sx=size.width/300,sy=size.height/150;
for(int i=0;i<points.length-1;i++){final a=points[i],b=points[i+1];if(a!=null&&b!=null)canvas.drawLine(Offset(a.dx*sx,a.dy*sy),Offset(b.dx*sx,b.dy*sy),paint);}}
@override bool shouldRepaint(covariant CustomPainter old)=>true;}
