import 'dart:async';
import 'package:nfc_manager/nfc_manager.dart';
import '../core/constants/app_constants.dart';

/// Service for handling NFC operations using nfc_manager
class NFCService {
  static final NFCService _instance = NFCService._internal();
  factory NFCService() => _instance;
  NFCService._internal();

  bool _isInitialized = false;
  bool _isScanning = false;
  StreamController<String>? _tagStreamController;

  /// Initialize NFC service
  Future<bool> initialize() async {
    if (_isInitialized) {
      return true;
    }

    try {
      final isAvailable = await NfcManager.instance.isAvailable();
      _isInitialized = isAvailable;
      return isAvailable;
    } catch (e) {
      _isInitialized = false;
      return false;
    }
  }

  /// Check if NFC is available on the device
  Future<bool> isNFCAvailable() async {
    try {
      return await NfcManager.instance.isAvailable();
    } catch (e) {
      return false;
    }
  }

  /// Check if NFC is enabled
  Future<bool> isNFCEnabled() async {
    try {
      return await NfcManager.instance.isAvailable();
    } catch (e) {
      return false;
    }
  }

  /// Start scanning for NFC tags
  Future<String?> startScanning() async {
    if (_isScanning) {
      return null;
    }

    if (!_isInitialized) {
      final initialized = await initialize();
      if (!initialized) {
        throw Exception('NFC service not initialized');
      }
    }

    final isAvailable = await isNFCAvailable();
    if (!isAvailable) {
      throw Exception(AppConstants.nfcNotAvailable);
    }

    _isScanning = true;

    try {
      String? nfcTagId;

      await NfcManager.instance.startSession(
        pollingOptions: {
          NfcPollingOption.iso14443,
          NfcPollingOption.iso15693,
          NfcPollingOption.iso18092,
        },
        onDiscovered: (NfcTag tag) async {
          try {
            // Extract NFC tag identifier from tag.data
            // Use dynamic access to work around protected member restriction
            final tagData = (tag as dynamic).data as Map<String, dynamic>?;
            
            if (tagData != null) {
              // Try to get identifier directly
              final identifier = tagData['identifier'];
              
              if (identifier != null && identifier is List<int>) {
                // Convert List<int> to hex string
                nfcTagId = identifier
                    .map((e) => e.toRadixString(16).padLeft(2, '0'))
                    .join(':');
              } else {
                // Fallback: Try to get identifier from technology-specific data
                final nfca = tagData['nfca'] as Map<String, dynamic>?;
                final nfcb = tagData['nfcb'] as Map<String, dynamic>?;
                final nfcf = tagData['nfcf'] as Map<String, dynamic>?;
                final nfcv = tagData['nfcv'] as Map<String, dynamic>?;
                
                final techIdentifier = nfca?['identifier'] ?? 
                    nfcb?['identifier'] ?? 
                    nfcf?['identifier'] ?? 
                    nfcv?['identifier'];
                
                if (techIdentifier != null && techIdentifier is List<int>) {
                  nfcTagId = techIdentifier
                      .map((e) => e.toRadixString(16).padLeft(2, '0'))
                      .join(':');
                }
              }
            }

            // Stop session after getting tag
            await NfcManager.instance.stopSession();
          } catch (e) {
            await NfcManager.instance.stopSession();
          }
        },
      );

      _isScanning = false;
      return nfcTagId;
    } catch (e) {
      _isScanning = false;
      rethrow;
    }
  }

  /// Start continuous scanning for NFC tags
  Stream<String> startContinuousScanning() {
    if (_tagStreamController != null && !_tagStreamController!.isClosed) {
      return _tagStreamController!.stream;
    }

    _tagStreamController = StreamController<String>();

    NfcManager.instance.startSession(
      pollingOptions: {
        NfcPollingOption.iso14443,
        NfcPollingOption.iso15693,
        NfcPollingOption.iso18092,
      },
      onDiscovered: (NfcTag tag) async {
        try {
          String? nfcTagId;
          
          // Extract NFC tag identifier from tag.data
          // Use dynamic access to work around protected member restriction
          final tagData = (tag as dynamic).data as Map<String, dynamic>?;
          
          if (tagData != null) {
            // Try to get identifier directly
            final identifier = tagData['identifier'];
            
            if (identifier != null && identifier is List<int>) {
              // Convert List<int> to hex string
              nfcTagId = identifier
                  .map((e) => e.toRadixString(16).padLeft(2, '0'))
                  .join(':');
            } else {
              // Fallback: Try to get identifier from technology-specific data
              final nfca = tagData['nfca'] as Map<String, dynamic>?;
              final nfcb = tagData['nfcb'] as Map<String, dynamic>?;
              final nfcf = tagData['nfcf'] as Map<String, dynamic>?;
              final nfcv = tagData['nfcv'] as Map<String, dynamic>?;
              
              final techIdentifier = nfca?['identifier'] ?? 
                  nfcb?['identifier'] ?? 
                  nfcf?['identifier'] ?? 
                  nfcv?['identifier'];
              
              if (techIdentifier != null && techIdentifier is List<int>) {
                nfcTagId = techIdentifier
                    .map((e) => e.toRadixString(16).padLeft(2, '0'))
                    .join(':');
              }
            }
          }

          if (nfcTagId != null && !_tagStreamController!.isClosed) {
            _tagStreamController!.add(nfcTagId);
          }
        } catch (e) {
          // Handle error
        }
      },
    );

    return _tagStreamController!.stream;
  }

  /// Stop scanning for NFC tags
  Future<void> stopScanning() async {
    _isScanning = false;
    try {
      await NfcManager.instance.stopSession();
    } catch (e) {
      // Ignore errors
    }
    _tagStreamController?.close();
    _tagStreamController = null;
  }

  /// Get current scanning status
  bool get isScanning => _isScanning;

  /// Dispose resources
  void dispose() {
    stopScanning();
    _isInitialized = false;
  }
}
