import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';



final FirebaseAuth _auth=FirebaseAuth.instance;
final FirebaseFirestore _firestore=FirebaseFirestore.instance;


Future<void> LoginMethod(String email,String pass,BuildContext context)async{
  try{
    _auth.signInWithEmailAndPassword(email: email, password: pass).then((value){
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تسجيل الدخول بنجاح!')),
      );
      Navigator.pop(context, email); // العودة وإرسال اسم/بريد المستخدم
    });
  }
  catch(e){
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.toString())),
    );
  }
}



Future<void> CreateDataUser(String uid,String name,String email,BuildContext context)async {
  await FirebaseFirestore.instance.collection('users').doc(uid).set({
    'uid': uid,
    'name': name,
    'email':email,
    'role': 'student', // تحديد الدور تلقائياً
    'createdAt': FieldValue.serverTimestamp(),
    'lastLogin': FieldValue.serverTimestamp(),
    'totalSessionsCount': 0,
    'totalTimeSpentInSeconds': 0,
  });
}