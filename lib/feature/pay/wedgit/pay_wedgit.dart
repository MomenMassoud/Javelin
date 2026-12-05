import 'package:chatbot/feature/home/View/home_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';



class PayWedgit extends StatefulWidget{
  @override
  State<StatefulWidget> createState() {
    return _PayWidget();
  }
}


class _PayWidget extends State<PayWedgit>{
  final FirebaseFirestore _firestore=FirebaseFirestore.instance;
  bool pay=true;
  @override
  void initState() {
    super.initState();
    CheckPay();
  }
  void CheckPay()async {
    try{
      String pay_fire="";
     await _firestore.collection('const').doc("GQaFwDj5CQeKDgwQswTs").get().then((value){
        pay_fire=value.get("run");
      }).then((value){
        pay=bool.parse(pay_fire);
        setState(() {
          pay;
        });
      });
    }
    catch(e){
      print(e);
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: pay?HomeView():Center(
        child: Text("You Are Not Pay The Cost!,\n You Can't Use My App"),
      ),
    );
  }
}