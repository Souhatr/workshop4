import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:waiting_room_app/models/client.dart';

class QueueProvider extends ChangeNotifier {
  final List<Client> _clients = [];
  List<Client> get clients => _clients;
  final SupabaseClient _supabase;
  StreamSubscription<SupabaseStreamEvent>? _subscription;

  // Default constructor
  QueueProvider() : _supabase = Supabase.instance.client {
    _fetchInitialClients();
    _setupRealtimeSubscription();
  }
  @visibleForTesting
  QueueProvider.forTesting(this._supabase):super();

  Future<void> _fetchInitialClients() async {
    try {
      final response = await _supabase
          .from('clients')
          .select()
          .order('created_at', ascending: true);
      _clients.clear();
      _clients.addAll((response as List<dynamic>).map((item) => Client.fromMap(item)));
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching clients: $e');
    }
  }

  void _setupRealtimeSubscription() {
    _subscription = _supabase
        .from('clients')
        .stream(primaryKey: ['id'])
        .listen((List<Map<String, dynamic>> data) {
          _clients.clear();
          _clients.addAll(data.map(Client.fromMap));
          _clients.sort((a, b) => a.createdAt.compareTo(b.createdAt));
          notifyListeners();
        }, onError: (error) {
          debugPrint('Realtime subscription error: $error');
        });
  }

  Future<void> addClient(String name) async {
    if (name.trim().isEmpty) {
      debugPrint('Cannot add empty client name');
      return;
    }
    try {
      await _supabase.from('clients').insert({'name': name.trim()});
      debugPrint('Client added: $name');
    } catch (e) {
      debugPrint('Failed to add client: $e');
      throw Exception('Failed to add client');
    }
  }

  Future<void> removeClient(String id) async {
    try {
      await _supabase.from('clients').delete().eq('id', id);
      debugPrint('Client removed: $id');
    } catch (e) {
      debugPrint('Failed to remove client: $e');
      throw Exception('Failed to remove client');
    }
  }

  Future<void> nextClient() async {
    if (_clients.isEmpty) {
      debugPrint('Queue is empty!');
      return;
    }
    final firstClient = _clients.first;
    await removeClient(firstClient.id);
    debugPrint('Next client: ${firstClient.name}');
  }
  
  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}