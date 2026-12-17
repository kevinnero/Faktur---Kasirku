import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

void main() => runApp(const MyApp());
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override Widget build(BuildContext c) => MaterialApp(debugShowCheckedModeBanner:false, theme:ThemeData(useMaterial3:true,colorSchemeSeed:Colors.blue), home:const HomePage());
}
class Product{String name;int price;Product(this.name,this.price);Map toJson()=>{'name':name,'price':price};factory Product.fromJson(Map j)=>Product(j['name'],j['price']);}
class Invoice{String no,customer,date;int total,debt;List items;Invoice(this.no,this.customer,this.date,this.total,this.debt,this.items);Map toJson()=>{'no':no,'customer':customer,'date':date,'total':total,'debt':debt,'items':items};factory Invoice.fromJson(Map j)=>Invoice(j['no'],j['customer'],j['date'],j['total'],j['debt']??0,j['items']);}

class HomePage extends StatefulWidget{const HomePage({super.key});@override State<HomePage> createState()=>_S();}
class _S extends State<HomePage>{
int tab=0;List<Product> products=[];List<Invoice> history=[];List<Map> cart=[];
String shop='Toko Saya',watermark='LUNAS',logoPath='',wmPath='';
Color template=Colors.blue,textColor=Colors.black;
double wmOpacity=0.15,textBold=600; // 400 tipis - 900 tebal
final customerCtrl=TextEditingController(),payCtrl=TextEditingController();
final rupiah=NumberFormat.currency(locale:'id_ID',symbol:'Rp ',decimalDigits:0);
int sub(Map i)=>(i['price'] as int)*(i['qty'] as int);
int disc(Map i)=>(sub(i)*((i['discount']??0) as num)/100).round();
int get total=>cart.fold(0,(a,b)=>a+sub(b)-disc(b));
int get pay=>int.tryParse(payCtrl.text)??0;
int get debt=> total>pay?total-pay:0;
FontWeight get fw=>FontWeight.values[((textBold/100).round()-1).clamp(0,8)];

@override void initState(){super.initState();load();}
Future load()async{final p=await SharedPreferences.getInstance();setState((){
shop=p.getString('shop')??shop;watermark=p.getString('wm')??watermark;logoPath=p.getString('logo')??'';wmPath=p.getString('wmPath')??'';
wmOpacity=p.getDouble('wmOpacity')??0.15;textBold=p.getDouble('textBold')??600;
template=Color(p.getInt('template')??Colors.blue.value);textColor=Color(p.getInt('textColor')??Colors.black.value);
products=(jsonDecode(p.getString('products')??'[]')as List).map((e)=>Product.fromJson(e)).toList();
history=(jsonDecode(p.getString('history')??'[]')as List).map((e)=>Invoice.fromJson(e)).toList();});}
Future save()async{final p=await SharedPreferences.getInstance();
await p.setString('shop',shop);await p.setString('wm',watermark);await p.setString('logo',logoPath);await p.setString('wmPath',wmPath);
await p.setDouble('wmOpacity',wmOpacity);await p.setDouble('textBold',textBold);
await p.setInt('template',template.value);await p.setInt('textColor',textColor.value);
await p.setString('products',jsonEncode(products.map((e)=>e.toJson()).toList()));
await p.setString('history',jsonEncode(history.map((e)=>e.toJson()).toList()));}

void addToCart(Product p){final i=cart.indexWhere((e)=>e['name']==p.name);setState(()=>i>=0?cart[i]['qty']++:cart.add({'name':p.name,'price':p.price,'qty':1,'discount':0}));}
Future pick(bool isLogo)async{final img=await ImagePicker().pickImage(source:ImageSource.gallery);if(img!=null){setState(()=>isLogo?logoPath=img.path:wmPath=img.path);save();}}

String invoiceText(String no){var s='*$shop*\nFAKTUR $no\nPelanggan: ${customerCtrl.text}\n---\n';
for(var i in cart)s+='${i['name']} x${i['qty']} diskon ${i['discount']}% = ${rupiah.format(sub(i)-disc(i))}\n';
s+='---\nTotal: ${rupiah.format(total)}\nBayar: ${rupiah.format(pay)}\nHutang: ${rupiah.format(debt)}\nKembali: ${rupiah.format(pay>total?pay-total:0)}\nTerima kasih!';return s;}

Future saveInvoice()async{final no='INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
history.insert(0,Invoice(no,customerCtrl.text,DateFormat('dd/MM/yyyy').format(DateTime.now()),total,debt,List.from(cart)));await save();return no;}

Future checkoutWA()async{final no=await saveInvoice();await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(invoiceText(no))}'),mode:LaunchMode.externalApplication);setState((){cart.clear();payCtrl.clear();customerCtrl.clear();});}

Future makePdf({bool report=false})async{
final doc=pw.Document();
pw.MemoryImage? logo,wmImg;
if(logoPath.isNotEmpty&&File(logoPath).existsSync())logo=pw.MemoryImage(File(logoPath).readAsBytesSync());
if(wmPath.isNotEmpty&&File(wmPath).existsSync())wmImg=pw.MemoryImage(File(wmPath).readAsBytesSync());
final tc=PdfColor.fromInt(textColor.value);
doc.addPage(pw.Page(pageFormat:PdfPageFormat.a4,build:(c)=>pw.Stack(alignment:pw.Alignment.center,children:[
if(wmImg!=null)pw.Opacity(opacity:wmOpacity,child:pw.Image(wmImg,width:350)),
if(wmImg==null)pw.Opacity(opacity:wmOpacity,child:pw.Transform.rotate(angle:-0.5,child:pw.Text(watermark,style:pw.TextStyle(fontSize:60,fontWeight:pw.FontWeight.bold)))),
pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
pw.Row(children:[if(logo!=null)pw.Image(logo,width:60,height:60),pw.SizedBox(width:10),pw.Text(shop,style:pw.TextStyle(fontSize:22,fontWeight:pw.FontWeight.bold,color:tc))]),
pw.Text(report?'LAPORAN PENJUALAN':'FAKTUR PENJUALAN',style:pw.TextStyle(color:tc)),
pw.Divider(),
if(!report)...[
pw.Text('Pelanggan: ${customerCtrl.text}',style:pw.TextStyle(color:tc)),
...cart.map((i)=>pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[pw.Text('${i['name']} x${i['qty']} disc ${i['discount']}%',style:pw.TextStyle(color:tc)),pw.Text(rupiah.format(sub(i)-disc(i)),style:pw.TextStyle(color:tc))])),
pw.Divider(),pw.Text('Total: ${rupiah.format(total)}  Bayar: ${rupiah.format(pay)}  Hutang: ${rupiah.format(debt)}',style:pw.TextStyle(color:tc,fontWeight:pw.FontWeight.bold)),
],
if(report)...history.map((e)=>pw.Row(mainAxisAlignment:pw.MainAxisAlignment.spaceBetween,children:[pw.Text('${e.date} ${e.no} ${e.customer}',style:pw.TextStyle(color:tc)),pw.Text('${rupiah.format(e.total)} hutang ${rupiah.format(e.debt)}',style:pw.TextStyle(color:tc))])),
if(report)pw.Text('Total Omzet: ${rupiah.format(history.fold(0,(a,b)=>a+b.total))}',style:pw.TextStyle(color:tc,fontWeight:pw.FontWeight.bold)),
])])));
await Printing.sharePdf(bytes:await doc.save(),filename:report?'laporan.pdf':'faktur.pdf');
}

@override Widget build(BuildContext c){
final pages=[kasir(),produk(),riwayat(),hutangPage(),setting()];
return Scaffold(appBar:AppBar(title:Text(shop),backgroundColor:template,foregroundColor:Colors.white),body:pages[tab],
bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(i)=>setState(()=>tab=i),destinations:const[
NavigationDestination(icon:Icon(Icons.point_of_sale),label:'Kasir'),
NavigationDestination(icon:Icon(Icons.inventory),label:'Produk'),
NavigationDestination(icon:Icon(Icons.receipt_long),label:'Riwayat'),
NavigationDestination(icon:Icon(Icons.money_off),label:'Hutang'),
NavigationDestination(icon:Icon(Icons.settings),label:'Template')]));}

Widget kasir()=>ListView(padding:const EdgeInsets.all(16),children:[
TextField(controller:customerCtrl,decoration:const InputDecoration(labelText:'Nama Pelanggan',border:OutlineInputBorder())),const SizedBox(height:12),
Wrap(spacing:8,children:products.map((p)=>ActionChip(label:Text('${p.name}\n${rupiah.format(p.price)}'),onPressed:()=>addToCart(p))).toList()),
const Divider(height:32),
...cart.asMap().entries.map((e){final i=e.value;return ListTile(
title:Text(i['name']),subtitle:Text('${rupiah.format(i['price'])} x${i['qty']}  diskon ${i['discount']}%'),
trailing:Text(rupiah.format(sub(i)-disc(i))),
onTap:()=>editDiscount(e.key));}),
const Text('Tap item di keranjang buat atur diskon',style:TextStyle(fontSize:12,color:Colors.grey)),
Text('Total: ${rupiah.format(total)}',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
TextField(controller:payCtrl,keyboardType:TextInputType.number,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Uang Bayar')),
Text(debt>0?'Hutang pelanggan: ${rupiah.format(debt)}':'Kembalian: ${rupiah.format(pay-total)}',style:TextStyle(color:debt>0?Colors.red:Colors.green,fontWeight:FontWeight.bold)),
const SizedBox(height:16),preview(),const SizedBox(height:16),
ElevatedButton.icon(onPressed:cart.isEmpty?null:checkoutWA,icon:const Icon(Icons.chat),label:const Text('Simpan & Kirim WhatsApp')),
OutlinedButton.icon(onPressed:cart.isEmpty?null:()async{await saveInvoice();await makePdf();},icon:const Icon(Icons.picture_as_pdf),label:const Text('Simpan & Buat PDF Faktur')),
]);

void editDiscount(int idx){final ctrl=TextEditingController(text:'${cart[idx]['discount']}');
showDialog(context:context,builder:(_)=>AlertDialog(title:Text('Diskon ${cart[idx]['name']} (%)'),
content:TextField(controller:ctrl,keyboardType:TextInputType.number),
actions:[TextButton(onPressed:(){setState(()=>cart[idx]['discount']=num.tryParse(ctrl.text)??0);Navigator.pop(context);},child:const Text('Simpan')),
TextButton(onPressed:(){setState(()=>cart.removeAt(idx));Navigator.pop(context);},child:const Text('Hapus Item'))]));}

Widget preview()=>Card(child:Stack(alignment:Alignment.center,children:[
if(wmPath.isNotEmpty)Opacity(opacity:wmOpacity,child:Image.file(File(wmPath),width:250)),
if(wmPath.isEmpty)Opacity(opacity:wmOpacity,child:Transform.rotate(angle:-0.5,child:Text(watermark,style:const TextStyle(fontSize:48,fontWeight:FontWeight.w900)))),
Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
Row(children:[if(logoPath.isNotEmpty)Image.file(File(logoPath),width:50,height:50),const SizedBox(width:10),
Text(shop,style:TextStyle(fontSize:20,fontWeight:fw,color:textColor))]),
Text('FAKTUR PENJUALAN',style:TextStyle(fontWeight:fw,color:textColor)),const Divider(),
...cart.map((i)=>Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
Text('${i['name']} x${i['qty']} -${i['discount']}%',style:TextStyle(fontWeight:fw,color:textColor)),
Text(rupiah.format(sub(i)-disc(i)),style:TextStyle(fontWeight:fw,color:textColor))])),
const Divider(),Align(alignment:Alignment.centerRight,child:Text('Total ${rupiah.format(total)}',style:TextStyle(fontWeight:fw,color:textColor))),
]))]));

Widget produk()=>Column(children:[Expanded(child:ListView.builder(itemCount:products.length,itemBuilder:(_,i)=>ListTile(title:Text(products[i].name),subtitle:Text(rupiah.format(products[i].price)),trailing:IconButton(icon:const Icon(Icons.delete),onPressed:(){setState(()=>products.removeAt(i));save();})))),
Padding(padding:const EdgeInsets.all(16),child:ElevatedButton(onPressed:addProduct,child:const Text('+ Tambah Produk')))]);
void addProduct(){final n=TextEditingController(),h=TextEditingController();
showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('Produk Baru'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:n,decoration:const InputDecoration(labelText:'Nama')),TextField(controller:h,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Harga'))]),
actions:[TextButton(onPressed:(){setState(()=>products.add(Product(n.text,int.parse(h.text))));save();Navigator.pop(context);},child:const Text('Simpan'))]));}

Widget riwayat(){final today=DateFormat('dd/MM/yyyy').format(DateTime.now());final omzet=history.where((e)=>e.date==today).fold(0,(a,b)=>a+b.total);
return ListView(padding:const EdgeInsets.all(16),children:[
Card(child:ListTile(title:const Text('Omzet Hari Ini'),subtitle:Text(rupiah.format(omzet),style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)))),
ElevatedButton.icon(onPressed:()=>makePdf(report:true),icon:const Icon(Icons.picture_as_pdf),label:const Text('Laporan PDF Lengkap')),
...history.map((e)=>ListTile(title:Text('${e.no} - ${e.customer}'),subtitle:Text('${e.date} hutang ${rupiah.format(e.debt)}'),trailing:Text(rupiah.format(e.total))))]);}

Widget hutangPage(){final list=history.where((e)=>e.debt>0).toList();
return ListView(padding:const EdgeInsets.all(16),children:[
Text('Total Hutang: ${rupiah.format(list.fold(0,(a,b)=>a+b.debt))}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold,color:Colors.red)),
...list.map((e)=>ListTile(title:Text(e.customer.isEmpty?'(tanpa nama)':e.customer),subtitle:Text('${e.no} ${e.date}'),trailing:ElevatedButton(onPressed:(){setState(()=>e.debt=0);save();},child:Text('Lunas ${rupiah.format(e.debt)}'))))]);}

Widget setting()=>ListView(padding:const EdgeInsets.all(16),children:[
TextFormField(initialValue:shop,decoration:const InputDecoration(labelText:'Nama Toko'),onChanged:(v){shop=v;save();setState((){});}),
TextFormField(initialValue:watermark,decoration:const InputDecoration(labelText:'Watermark Tulisan'),onChanged:(v){watermark=v;save();setState((){});}),
const SizedBox(height:12),
ElevatedButton.icon(onPressed:()=>pick(true),icon:const Icon(Icons.image),label:const Text('Upload Logo Toko')),
ElevatedButton.icon(onPressed:()=>pick(false),icon:const Icon(Icons.water_drop),label:const Text('Upload Gambar Watermark')),
if(wmPath.isNotEmpty)TextButton(onPressed:(){setState(()=>wmPath='');save();},child:const Text('Hapus Watermark Gambar, pakai tulisan')),
Text('Transparansi Watermark: ${(wmOpacity*100).round()}% ${wmOpacity<0.2?'(tipis)':wmOpacity>0.5?'(tebal)':''}'),
Slider(value:wmOpacity,min:0.03,max:0.9,onChanged:(v){setState(()=>wmOpacity=v);save();}),
Text('Ketebalan Teks Faktur: ${textBold.round()} ${textBold<=400?'(tipis)':textBold>=800?'(sangat tebal)':''}'),
Slider(value:textBold,min:300,max:900,divisions:6,onChanged:(v){setState(()=>textBold=v);save();}),
const Text('Warna Template'),colorRow(template,(c){template=c;}),
const Text('Warna Teks Faktur'),colorRow(textColor,(c){textColor=c;}),
const SizedBox(height:12),preview(),
]);
Widget colorRow(Color sel,Function(Color) f)=>Wrap(spacing:8,children:[Colors.blue,Colors.black,Colors.green,Colors.red,Colors.purple,Colors.orange,Colors.brown,Colors.grey]
.map((c)=>GestureDetector(onTap:(){setState(()=>f(c));save();},child:CircleAvatar(backgroundColor:c,child:sel==c?const Icon(Icons.check,color:Colors.white):null))).toList());
}
