
class Quote {
  final String text;
  final String author;
  const Quote(this.text, this.author);
}

/// Motivational budgeting/saving quotes, built into the app (works offline).
class QuoteService {
  QuoteService._();

  static const _fallback = <Quote>[
    Quote('A budget is telling your money where to go instead of wondering where it went.',
        'John C. Maxwell'),
    Quote('Do not save what is left after spending, but spend what is left after saving.',
        'Warren Buffett'),
    Quote('Beware of little expenses; a small leak will sink a great ship.',
        'Benjamin Franklin'),
    Quote('The art is not in making money, but in keeping it.', 'Proverb'),
    Quote('A penny saved is a penny earned.', 'Benjamin Franklin'),
    Quote('Wealth consists not in having great possessions, but in having few wants.',
        'Epictetus'),
    Quote('Money looks better in the bank than on your feet.', 'Sophia Amoruso'),
    Quote('Every time you borrow money, you’re robbing your future self.',
        'Nathan W. Morris'),
  ];

  /// Several quotes for the Home carousel. Served from the built-in list: no
  /// network call, so nothing is fetched from third-party sites and the user's
  /// IP address is never shared for this.
  static Future<List<Quote>> fetchMany(int n) async {
    final list = List<Quote>.from(_fallback)..shuffle();
    return list.take(n).toList();
  }
}
