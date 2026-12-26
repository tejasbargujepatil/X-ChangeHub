import 'dart:js_interop';

@JS('xchPay')
external JSPromise<JSBoolean> _pay(JSString key, JSString id);
Future<bool> openPayment(String key, String id) async =>
    (await _pay(key.toJS, id.toJS).toDart).toDart;
