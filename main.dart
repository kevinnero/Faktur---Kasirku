import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
    home: const HomePage(),
  );
}

class Product {
  String name; int price;
  Product(this.name, this.price);
  Map toJson() => {'name': name, 'price': price};
  factory Product.fromJson(Map j) => Product(j['name'], j['price']);
}

class Invoice {
  String no, customer, date; int total; List items;
  Invoice(this.no, this.customer, this.date, this.total, this.items);
  Map toJson() => {'no':no,'customer':customer,'date':date,'total':total,'items':items};
  factory Invoice.fromJson(Map j) => Invoice(j['no'],j['customer'],j['date'],j['total'],j['items']);
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  List<Product> products = [];
  List<Invoice> history = [];
  List<Map> cart = []; // {name, price, qty}
  String shop = 'Toko Saya', watermark = 'LUNAS', logoPath = '';
  Color template = Colors.blue;
  final customerCtrl = TextEditingController();
  final payCtrl = TextEditingController();
  final rupiah = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  int get total => cart.fold(0, (a,b)=> a + (b['price'] as int)*(b['qty'] as int));
  int get pay => int.tryParse(payCtrl.text) ?? 0;

  @override void initState(){ super.initState(); load(); }

  Future load() async {
    final p = await SharedPreferences.getInstance();
    setState((){
      shop = p.getString('shop') ?? shop;
      watermark = p.getString('wm') ?? watermark;
      logoPath = p.getString('logo') ?? '';
      products = (jsonDecode(p.getString('products') ?? '[]') as List).map((e)=>Product.fromJson(e)).toList();
      history = (jsonDecode(p.getString('history') ?? '[]') as List).map((e)=>Invoice.fromJson(e)).toList();
    });
  }
  Future save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('shop', shop);
    await p.setString('wm', watermark);
    await p.setString('logo', logoPath);
    await p.setString('products', jsonEncode(products.map((e)=>e.toJson()).toList()));
    await p.setString('history', jsonEncode(history.map((e)=>e.toJson()).toList()));
  }

  void addToCart(Product p){
    final i = cart.indexWhere((e)=>e['name']==p.name);
    setState(()=> i>=0 ? cart[i]['qty']++ : cart.add({'name':p.name,'price':p.price,'qty':1}));
  }

  Future pickLogo() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery);
    if(img!=null){ setState(()=>logoPath=img.path); save(); }
  }

  String invoiceText(String no){
    var s = '*$shop*\nFAKTUR $no\nPelanggan: ${customerCtrl.text}\n---\n';
    for(var i in cart) s += '${i['name']} x${i['qty']} = ${rupiah.format(i['price']*i['qty'])}\n';
    s += '---\nTotal: ${rupiah.format(total)}\nBayar: ${rupiah.format(pay)}\nKembali: ${rupiah.format(pay-total)}\n\nTerima kasih!';
    return s;
  }

  Future checkoutWA() async {
    final no = 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    history.insert(0, Invoice(no, customerCtrl.text, DateFormat('dd/MM/yyyy').format(DateTime.now()), total, cart));
    await save();
    final url = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(invoiceText(no))}');
    await launchUrl(url, mode: LaunchMode.externalApplication);
    setState((){ cart.clear(); payCtrl.clear(); customerCtrl.clear(); });
  }

  @override Widget build(BuildContext context){
    final pages = [kasirPage(), produkPage(), riwayatPage(), settingPage()];
    return Scaffold(
      appBar: AppBar(title: Text(shop), backgroundColor: template, foregroundColor: Colors.white),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab, onDestinationSelected: (i)=>setState(()=>tab=i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.point_of_sale), label: 'Kasir'),
          NavigationDestination(icon: Icon(Icons.inventory), label: 'Produk'),
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Riwayat'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Template'),
        ],
      ),
    );
  }

  Widget kasirPage() => ListView(padding: const EdgeInsets.all(16), children: [
    TextField(controller: customerCtrl, decoration: const InputDecoration(labelText: 'Nama Pelanggan', border: OutlineInputBorder())),
    const SizedBox(height:12),
    const Text('Pilih Produk', style: TextStyle(fontWeight: FontWeight.bold)),
    Wrap(spacing:8, children: products.map((p)=> ActionChip(label: Text('${p.name}\n${rupiah.format(p.price)}'), onPressed: ()=>addToCart(p))).toList()),
    const Divider(height:32),
    ...cart.map((i)=> ListTile(title: Text(i['name']), subtitle: Text('${rupiah.format(i['price'])} x ${i['qty']}'), trailing: Text(rupiah.format(i['price']*i['qty'])))),
    Text('Total: ${rupiah.format(total)}', style: const TextStyle(fontSize:20, fontWeight:FontWeight.bold)),
    TextField(controller: payCtrl, keyboardType: TextInputType.number, onChanged: (_)=>setState((){}), decoration: const InputDecoration(labelText: 'Uang Bayar')),
    Text('Kembalian: ${rupiah.format(pay-total)}'),
    const SizedBox(height:16),
    previewFaktur(),
    const SizedBox(height:16),
    ElevatedButton.icon(onPressed: cart.isEmpty?null:checkoutWA, icon: const Icon(Icons.chat), label: const Text('Simpan & Kirim ke WhatsApp')),
  ]);

  Widget previewFaktur() => Card(child: Stack(alignment: Alignment.center, children: [
    Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        if(logoPath.isNotEmpty) Image.file(File(logoPath), width:50, height:50),
        const SizedBox(width:10),
        Text(shop, style: TextStyle(fontSize:20, fontWeight:FontWeight.bold, color:template)),
      ]),
      const Text('FAKTUR PENJUALAN'),
      const Divider(),
      ...cart.map((i)=> Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children:[Text('${i['name']} x${i['qty']}'), Text(rupiah.format(i['price']*i['qty']))])),
      const Divider(),
      Align(alignment: Alignment.centerRight, child: Text('Total ${rupiah.format(total)}', style: const TextStyle(fontWeight:FontWeight.bold))),
    ])),
    Transform.rotate(angle:-0.5, child: Text(watermark, style: TextStyle(fontSize:48, fontWeight:FontWeight.w900, color:Colors.black.withOpacity(0.12)))),
  ]));

  Widget produkPage() => Column(children: [
    Expanded(child: ListView.builder(itemCount: products.length, itemBuilder: (_,i)=> ListTile(
      title: Text(products[i].name), subtitle: Text(rupiah.format(products[i].price)),
      trailing: IconButton(icon: const Icon(Icons.delete), onPressed: (){setState(()=>products.removeAt(i)); save();}),
    ))),
    Padding(padding: const EdgeInsets.all(16), child: ElevatedButton(onPressed: addProductDialog, child: const Text('+ Tambah Produk Tetap'))),
  ]);

  void addProductDialog(){
    final n=TextEditingController(), h=TextEditingController();
    showDialog(context: context, builder: (_)=> AlertDialog(title: const Text('Produk Baru'), content: Column(mainAxisSize: MainAxisSize.min, children:[
      TextField(controller:n, decoration: const InputDecoration(labelText:'Nama')),
      TextField(controller:h, keyboardType:TextInputType.number, decoration: const InputDecoration(labelText:'Harga')),
    ]), actions:[TextButton(onPressed:(){
      setState(()=>products.add(Product(n.text, int.parse(h.text)))); save(); Navigator.pop(context);
    }, child: const Text('Simpan'))]));
  }

  Widget riwayatPage(){
    final today = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final omzet = history.where((e)=>e.date==today).fold(0,(a,b)=>a+b.total);
    return ListView(padding: const EdgeInsets.all(16), children:[
      Card(child: ListTile(title: const Text('Omzet Hari Ini'), subtitle: Text(rupiah.format(omzet), style: const TextStyle(fontSize:20, fontWeight:FontWeight.bold)))),
      ...history.map((e)=> ListTile(title: Text('${e.no} - ${e.customer}'), subtitle: Text(e.date), trailing: Text(rupiah.format(e.total)))),
    ]);
  }

  Widget settingPage() => ListView(padding: const EdgeInsets.all(16), children:[
    TextFormField(initialValue: shop, decoration: const InputDecoration(labelText:'Nama Toko'), onChanged:(v){shop=v; save(); setState((){});}),
    TextFormField(initialValue: watermark, decoration: const InputDecoration(labelText:'Watermark (LUNAS/ASLI)'), onChanged:(v){watermark=v; save(); setState((){});}),
    const SizedBox(height:16),
    ElevatedButton.icon(onPressed: pickLogo, icon: const Icon(Icons.image), label: const Text('Upload Logo Toko')),
    const SizedBox(height:16),
    const Text('Warna Template'),
    Wrap(spacing:8, children:[Colors.blue, Colors.black, Colors.green, Colors.red, Colors.purple].map((c)=>
      GestureDetector(onTap:()=>setState(()=>template=c), child: CircleAvatar(backgroundColor:c, child: template==c?const Icon(Icons.check,color:Colors.white):null))
    ).toList()),
  ]);
}
