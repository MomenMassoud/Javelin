import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';


class ShowHistory extends StatefulWidget{
  String id;String name;
  ShowHistory(this.id,this.name);
  @override
  State<StatefulWidget> createState() {
    return _ShowHistory();
  }

}


class _ShowHistory extends State<ShowHistory>{
  final FirebaseFirestore _firestore=FirebaseFirestore.instance;
  void DeleteHistory()async{
    Map<String, dynamic>? usersMap2;
    await for (var snapshots in _firestore.collection('users').doc(widget.id).collection("history").snapshots()) {
      for(int i=0;i<snapshots.docs.length;i++){
        String id=snapshots.docs[i].id;
        _firestore.collection('users').doc(widget.id).collection("history").doc(id).delete();
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.of(context).size.height;
    return Scaffold(
      appBar: AppBar(
        title: Text("History Search Of ${widget.name}"),actions: [
          ElevatedButton(onPressed: (){
            DeleteHistory();
      }, child: Text("Delete History"))]

      ),
      body: ListView(
        children: [
          StreamBuilder<QuerySnapshot>(
            stream: _firestore.collection('users').doc(widget.id).collection("history").snapshots(),
            builder: (context, snapshot) {
              List<DataRow> rows = [];
              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(backgroundColor: Colors.blue),
                );
              }
              final masseges = snapshot.data?.docs;
              for (var massege in masseges!.reversed){
                DataRow row = DataRow(
                  cells: [
                    DataCell(Text(massege.get('msg'))),
                    DataCell(Text(massege.get('time'))),
                  ],
                );
                rows.add(row);
              }
              if(masseges.length>0){
                return DataTable(
                  columnSpacing: 5.0,
                  horizontalMargin: 0,
                  dividerThickness: 2.0,
                  columns: [
                    DataColumn(
                        label: SizedBox(
                          height: screenHeight * 0.08,
                          child: Center(
                            child: Padding(
                              padding:
                              const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10),
                              child: Text('MSG',
                              ),
                            ),
                          ),
                        )),
                    DataColumn(
                        label: SizedBox(
                          height: screenHeight * 0.08,
                          child: Center(
                            child: Padding(
                              padding:
                              const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10),
                              child: Text('Time',
                              ),
                            ),
                          ),
                        )),
                  ],
                  rows: rows,
                );
              }
              else{
                return Center(
                  child: Text("No Data"),
                );
              }
              
            },
          ) ,
        ],
      )
    );
  }

}