enum ContentType { live, movie, series }

enum StreamFormat {
  ts('MPEG-TS (.ts)'),
  m3u8('HLS (.m3u8)'),
  auto('Padrão do servidor');

  const StreamFormat(this.label);

  final String label;
}
