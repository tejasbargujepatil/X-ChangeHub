import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../core/design_system/light.dart';
import '../../services/growth.dart';

class AudioInterview extends StatefulWidget {
  const AudioInterview(this.h, this.profile, {super.key});
  final Growth h;
  final Data profile;
  @override
  State<AudioInterview> createState() => _AudioCall();
}

class _AudioCall extends State<AudioInterview> with WidgetsBindingObserver {
  RTCPeerConnection? peer;
  RTCDataChannel? channel;
  MediaStream? stream;
  Timer? expiry, timeout;
  bool ended = false,
      muted = false,
      talking = false,
      connected = false,
      finishing = false;
  String status = 'Connecting…', text = '';
  int answers = 0;
  final turns = <String>{};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timeout = Timer(
      const Duration(seconds: 40),
      () => fail('Connection timed out. Try Voice mode.'),
    );
    start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused ||
        s == AppLifecycleState.hidden ||
        s == AppLifecycleState.detached)
      fail('Call ended while the app was in the background.');
  }

  void fail(String reason) {
    if (ended || !mounted) return;
    setState(() => status = reason);
    close();
  }

  void close() {
    if (ended) return;
    ended = true;
    timeout?.cancel();
    expiry?.cancel();
    for (final track in stream?.getTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = false;
      unawaited(track.stop());
    }
    unawaited(channel?.close());
    unawaited(peer?.close());
    unawaited(stream?.dispose());
    unawaited(peer?.dispose());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    close();
    super.dispose();
  }

  Future<void> start() async {
    try {
      final audio = await navigator.mediaDevices.getUserMedia({
        'video': false,
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
      });
      if (ended) {
        for (final t in audio.getTracks()) {
          await t.stop();
        }
        await audio.dispose();
        return;
      }
      stream = audio;
      final pc = await createPeerConnection({'sdpSemantics': 'unified-plan'});
      if (ended) {
        await pc.dispose();
        return;
      }
      peer = pc;
      pc.onConnectionState = (state) {
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed)
          fail('Connection lost. Try Voice mode.');
      };
      await pc.addTrack(audio.getAudioTracks().first, audio);
      final dc = await pc.createDataChannel('oai-events', RTCDataChannelInit());
      if (ended) {
        await dc.close();
        return;
      }
      channel = dc;
      dc.onMessage = (event) {
        if (ended || event.isBinary) return;
        try {
          handle(jsonDecode(event.text) as Data);
        } catch (_) {
          fail('Could not read call events.');
        }
      };
      dc.onDataChannelState = (state) {
        if (ended) return;
        if (state == RTCDataChannelState.RTCDataChannelOpen && !connected) {
          timeout?.cancel();
          setState(() {
            connected = true;
            status = 'Listening';
          });
          expiry = Timer(const Duration(minutes: 9), finish);
          send({'type': 'response.create'});
        } else if (state == RTCDataChannelState.RTCDataChannelClosed) {
          fail('Call disconnected.');
        }
      };
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      if (ended) return;
      final result = await widget.h.request('audioInterview', {
        ...widget.profile,
        'sdp': offer.sdp,
      });
      if (ended) return;
      await pc.setRemoteDescription(
        RTCSessionDescription(result['sdp'] as String, 'answer'),
      );
    } catch (e) {
      fail(
        e is HubError
            ? e.message
            : 'Check microphone access and your connection. Voice mode is still available.',
      );
    }
  }

  Future<void> send(Data event) async {
    try {
      await channel!.send(RTCDataChannelMessage(jsonEncode(event)));
    } catch (_) {
      fail('Call interrupted.');
    }
  }

  void handle(Data e) {
    switch (e['type']) {
      case 'error':
        if (!finishing) fail('Audio service unavailable. Try Voice mode.');
        return;
      case 'input_audio_buffer.speech_started':
        talking = false;
        status = 'Listening';
        break;
      case 'input_audio_buffer.committed':
        if (e['item_id'] is String) turns.add(e['item_id']);
        answers = turns.length;
        break;
      case 'output_audio_buffer.started':
        talking = true;
        status = 'Xubi is speaking';
        break;
      case 'output_audio_buffer.stopped':
        talking = false;
        status = 'Listening';
        break;
      case 'response.output_audio_transcript.done':
        text = e['transcript'] ?? '';
        break;
      case 'response.done':
        final response = e['response'];
        if (finishing &&
            response?['metadata']?['kind'] == 'review' &&
            response['status'] == 'completed') {
          final lines = <String>[];
          for (final item in response['output'] ?? []) {
            for (final part in item['content'] ?? []) {
              if (part['text'] is String) lines.add(part['text']);
            }
          }
          if (lines.isNotEmpty) {
            close();
            Navigator.pop(context, lines.join('\n'));
            return;
          }
        }
        break;
      default:
        return;
    }
    if (mounted) setState(() {});
  }

  Future<void> finish() async {
    if (ended || finishing) return;
    if (answers == 0) {
      fail('No answers received.');
      return;
    }
    setState(() {
      finishing = true;
      muted = true;
    });
    for (final track in stream!.getAudioTracks()) {
      track.enabled = false;
    }
    expiry?.cancel();
    timeout = Timer(
      const Duration(seconds: 30),
      () => fail('Could not finish the report.'),
    );
    await send({'type': 'response.cancel'});
    await send({'type': 'output_audio_buffer.clear'});
    await send({
      'type': 'response.create',
      'response': {
        'metadata': {'kind': 'review'},
        'output_modalities': ['text'],
        'instructions':
            'End interview. Assess actual answers only. Write exactly five lines. WIN| specific strength. GAP| missing detail. FIX| better wording. DRILL| exercise with success criterion. SKILLS| five comma-separated integers 1 to 5 for relevance, clarity, evidence, reasoning, impact respectively. No accent scoring. No markdown.',
      },
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Live interview')),
    body: SafeArea(
      child: ListView(
        padding: Grid8.page,
        children: [
          CallGlass(
            speaking: talking,
            listening: connected && !muted && !ended,
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(
                    ended
                        ? Icons.call_end
                        : talking
                        ? Icons.graphic_eq
                        : muted
                        ? Icons.mic_off
                        : Icons.mic,
                    size: 64,
                    color: Colors.white,
                  ),
                  Text(
                    ended
                        ? status
                        : finishing
                        ? 'Preparing feedback…'
                        : muted
                        ? 'Muted'
                        : status,
                    style: const TextStyle(color: Colors.white, fontSize: 20),
                  ),
                ],
              ),
            ),
          ),
          if (connected && !ended && !finishing) ...[
            OutlinedButton(
              onPressed: () {
                setState(() => muted = !muted);
                for (final t in stream!.getAudioTracks()) {
                  t.enabled = !muted;
                }
              },
              child: Text(muted ? 'Unmute' : 'Mute'),
            ),
            FilledButton(
              onPressed: answers > 0 ? finish : null,
              child: const Text('Finish and get report'),
            ),
            if (text.isNotEmpty)
              ExpansionTile(
                title: const Text('Last question'),
                children: [SelectableText(text)],
              ),
          ],
          TextButton(
            onPressed: () {
              close();
              Navigator.pop(context);
            },
            child: Text(ended ? 'Back to setup' : 'Leave without report'),
          ),
        ],
      ),
    ),
  );
}
