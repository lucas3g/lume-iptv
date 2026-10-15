import 'package:equatable/equatable.dart';

class EpgProgram extends Equatable {
  const EpgProgram({
    required this.title,
    required this.start,
    required this.end,
    this.description,
    this.hasArchive = false,
  });

  final String title;
  final String? description;
  final DateTime start;
  final DateTime end;
  final bool hasArchive;

  bool isLive(DateTime now) => !now.isBefore(start) && now.isBefore(end);
  bool isPast(DateTime now) => !end.isAfter(now);
  Duration get length => end.difference(start);

  @override
  List<Object?> get props => [title, start, end];
}
