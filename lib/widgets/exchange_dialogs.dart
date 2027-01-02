import '../services/exchange_calendar.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import '../../config/theme.dart';
import '../../models/user_model.dart';
import '../../models/skill_exchange_model.dart';

/// Dialog for sending an exchange request to another user
class RequestExchangeDialog extends StatefulWidget {
  final UserModel teacher;
  final String skillRequested;
  final List<String> mySkills;
  final int completedExchanges;

  const RequestExchangeDialog({
    super.key,
    required this.teacher,
    required this.skillRequested,
    required this.mySkills,
    this.completedExchanges = 0,
  });

  @override
  State<RequestExchangeDialog> createState() => _RequestExchangeDialogState();
}

class _RequestExchangeDialogState extends State<RequestExchangeDialog> {
  DateTime? suggested;
  Future<void> propose() async{
    final now=DateTime.now();
    final day=await showDatePicker(context:context,firstDate:now,lastDate:now.add(const Duration(days:90)),initialDate:now.add(const Duration(days:1)));
    if(day==null||!mounted)return;
    final time=await showTimePicker(context:context,initialTime:TimeOfDay.now());
    if(time==null||!mounted)return;
    final value=DateTime(day.year,day.month,day.day,time.hour,time.minute);
    if(!value.isAfter(DateTime.now())){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Choose a future time.')));
      return;
    }
    setState(()=>suggested=value);
  }
  String? _selectedSkillToOffer;
  final _messageController = TextEditingController();

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundImage: widget.teacher.profileImageUrl != null
                        ? NetworkImage(widget.teacher.profileImageUrl!)
                        : null,
                    child: widget.teacher.profileImageUrl == null
                        ? Text(
                            widget.teacher.fullName[0].toUpperCase(),
                            style: const TextStyle(fontSize: 32),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Request Exchange with',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white70,
                        ),
                  ),
                  Text(
                    widget.teacher.fullName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.star, color: Colors.amber, size: 20),
                      const SizedBox(width: 4),
                      Text(
                        '${widget.teacher.averageRating.toStringAsFixed(1)} • Level ${widget.teacher.level}',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // What you'll learn
                  _buildInfoCard(
                    icon: Icons.school,
                    color: AppTheme.primaryColor,
                    title: "You'll Learn",
                    content: widget.skillRequested,
                  ),
                  const SizedBox(height: 16),

                  // What you'll teach
                  Text(
                    widget.completedExchanges < 3
                        ? "What will you teach in return? (Optional for first 3 exchanges)"
                        : "What will you teach in return? (Required)",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        hint: Text(
                          widget.completedExchanges < 3
                              ? 'Select a skill to offer (optional)'
                              : 'Select a skill to offer',
                        ),
                        value: _selectedSkillToOffer,
                        items: [
                          if (widget.completedExchanges < 3)
                            const DropdownMenuItem(
                              value: 'none',
                              child: Row(
                                children: [
                                  Icon(Icons.card_giftcard, size: 20, color: AppTheme.successColor),
                                  SizedBox(width: 8),
                                  Text('No skill (Free Exchange)', style: TextStyle(color: AppTheme.successColor)),
                                ],
                              ),
                            ),
                          ...widget.mySkills.map((skill) {
                            return DropdownMenuItem(
                              value: skill,
                              child: Row(
                                children: [
                                  const Icon(Icons.lightbulb_outline, size: 20),
                                  const SizedBox(width: 8),
                                  Text(skill),
                                ],
                              ),
                            );
                          }).toList(),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _selectedSkillToOffer = value;
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  OutlinedButton.icon(onPressed:propose, icon:const Icon(Icons.event_available),label:Text(suggested==null?'Suggest a time':DateFormat.yMMMd().add_jm().format(suggested!))),
                  if(suggested!=null)TextButton(onPressed:()=>setState(()=>suggested=null),child:const Text('Remove proposed time')),
                  // Message (Optional)
                  Text(
                    "Add a message (optional)",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _messageController,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: InputDecoration(
                      hintText: 'Hi! I\'d love to exchange skills with you...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Info box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: widget.completedExchanges < 3
                          ? AppTheme.primaryColor.withOpacity(0.1)
                          : AppTheme.successColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: widget.completedExchanges < 3
                            ? AppTheme.primaryColor.withOpacity(0.3)
                            : AppTheme.successColor.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          widget.completedExchanges < 3
                              ? Icons.celebration
                              : Icons.info_outline,
                          color: widget.completedExchanges < 3
                              ? AppTheme.primaryColor
                              : AppTheme.successColor,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final remainingFree = 3 - widget.completedExchanges;
                              return Text(
                                widget.completedExchanges < 3
                                    ? 'Free Exchange! You have $remainingFree free ${remainingFree == 1 ? "exchange" : "exchanges"} available. No need to offer a skill in return yet!'
                                    : 'This is a peer-to-peer exchange. You must offer a skill to learn. Both of you will earn XP!',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: widget.completedExchanges < 3
                                      ? AppTheme.primaryColor
                                      : AppTheme.successColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Actions
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () {
                        // For first 3 exchanges, skill is optional
                        // After 3 exchanges, skill is required
                        if (widget.completedExchanges >= 3 && _selectedSkillToOffer == null) {
                          return;
                        }
                        Navigator.pop(context, {
                          'skillOffered': _selectedSkillToOffer == 'none' ? null : _selectedSkillToOffer,
                          'message': [if(suggested!=null)proposal(suggested!),_messageController.text.trim()].join('\n').trim(),
                        });
                      },
                      child: const Text('Send Request'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required Color color,
    required String title,
    required String content,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
                Text(
                  content,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog for scheduling an accepted exchange
class ScheduleExchangeDialog extends StatefulWidget {
  final SkillExchangeModel exchange;

  const ScheduleExchangeDialog({
    super.key,
    required this.exchange,
  });

  @override
  State<ScheduleExchangeDialog> createState() => _ScheduleExchangeDialogState();
}

class _ScheduleExchangeDialogState extends State<ScheduleExchangeDialog> {
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  int _duration=15;
  DateTime? get proposed=>proposedTime(widget.exchange.message);
  @override void initState(){
    super.initState();
    final time=proposed;
    if(time!=null && time.isAfter(DateTime.now()) && time.isBefore(DateTime.now().add(const Duration(days:91)))){
      _selectedDate=time;
      _selectedTime=TimeOfDay.fromDateTime(time);
    }
  }
  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (mounted && date != null) {
      setState(() {
        _selectedDate = date;
      });
    }
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (mounted && time != null) {
      setState(() {
        _selectedTime = time;
      });
    }
  }

  DateTime? get _scheduledDateTime {
    if (_selectedDate == null || _selectedTime == null) return null;
    return DateTime(
      _selectedDate!.year,
      _selectedDate!.month,
      _selectedDate!.day,
      _selectedTime!.hour,
      _selectedTime!.minute,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: AppTheme.successGradient,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.calendar_today,
                    color: Colors.white,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Schedule Exchange',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'with ${widget.exchange.requesterName}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Exchange details
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.swap_horiz, color: AppTheme.primaryColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'You teach: ${widget.exchange.skillRequested}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    'You learn: ${widget.exchange.skillOffered}',
                                    style: TextStyle(color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Date picker
                  Text(
                    'Select Date',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickDate,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today),
                          const SizedBox(width: 12),
                          Text(
                            _selectedDate == null
                                ? 'Choose a date'
                                : '${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Time picker
                  Text(
                    'Select Time',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickTime,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.access_time),
                          const SizedBox(width: 12),
                          Text(
                            _selectedTime == null
                                ? 'Choose a time'
                                : _selectedTime!.format(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Duration selector
                  Text(
                    'Session Duration',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [15, 30, 60, 90, 120].map((minutes) {
                      final isSelected = _duration == minutes;
                      return ChoiceChip(
                        label: Text('$minutes min'),
                        selected: isSelected,
                        onSelected: (selected) {
                          setState(() {
                            _duration = minutes;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  if(proposed!=null)Text('Requested time · ${DateFormat.yMMMd().add_jm().format(proposed!)}'),
                  const Text('Join from My Exchanges. Free accounts have 15 minutes of peer video per day.'),
                ],
              ),
            ),

            // Actions
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _scheduledDateTime == null
                          ? null
                          : () {
                              if(!_scheduledDateTime!.isAfter(DateTime.now())){
                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Choose a future time.')));
                                return;
                              }
                              
                              // Return the schedule data
                              Navigator.pop(context, {
                                'scheduledTime': _scheduledDateTime,
                                'duration': _duration,
                                'meetingLink': null,
                              });
                            },
                      child: const Text('Schedule Exchange'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog for rating a completed exchange
class RateExchangeDialog extends StatefulWidget {
  final SkillExchangeModel exchange;
  final bool isRequester;

  const RateExchangeDialog({
    super.key,
    required this.exchange,
    required this.isRequester,
  });

  @override
  State<RateExchangeDialog> createState() => _RateExchangeDialogState();
}

class _RateExchangeDialogState extends State<RateExchangeDialog> {
  double _rating = 4.0;
  final _reviewController = TextEditingController();

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  String get _partnerName {
    return widget.isRequester
        ? widget.exchange.teacherName
        : widget.exchange.requesterName;
  }

  String get _skillLearned {
    return widget.isRequester
        ? widget.exchange.skillRequested
        : widget.exchange.skillOffered;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.amber.shade400, Colors.orange.shade400],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.star,
                    color: Colors.white,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Rate Your Experience',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'with $_partnerName',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Exchange summary
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.check_circle,
                          color: AppTheme.successColor,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'You learned $_skillLearned!',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Rating
                  Text(
                    'How was your experience?',
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: RatingBar.builder(
                      initialRating: _rating,
                      minRating: 1,
                      direction: Axis.horizontal,
                      allowHalfRating: true,
                      itemCount: 5,
                      itemSize: 40,
                      itemBuilder: (context, _) => const Icon(
                        Icons.star,
                        color: Colors.amber,
                      ),
                      onRatingUpdate: (rating) {
                        setState(() {
                          _rating = rating;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _getRatingText(_rating),
                    style: TextStyle(
                      color: _getRatingColor(_rating),
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),

                  // Review
                  Text(
                    'Write a review (optional)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reviewController,
                    maxLines: 4,
                    maxLength: 500,
                    decoration: InputDecoration(
                      hintText: 'Share your thoughts about this exchange...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // XP info
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.stars, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          widget.isRequester
                              ? 'You earned 30 XP for learning!'
                              : 'You earned 50 XP for teaching!',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Actions
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Skip'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context, {
                          'rating': _rating,
                          'review': _reviewController.text.trim(),
                        });
                      },
                      child: const Text('Submit Rating'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getRatingText(double rating) {
    if (rating >= 4.5) return 'Excellent! ⭐';
    if (rating >= 3.5) return 'Great! 👍';
    if (rating >= 2.5) return 'Good 👌';
    if (rating >= 1.5) return 'Fair 😐';
    return 'Needs Improvement 😕';
  }

  Color _getRatingColor(double rating) {
    if (rating >= 4.5) return Colors.green;
    if (rating >= 3.5) return Colors.blue;
    if (rating >= 2.5) return Colors.orange;
    return Colors.red;
  }
}
