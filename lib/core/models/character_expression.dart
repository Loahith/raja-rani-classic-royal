/// Expressions dynamically displayed by character portraits during gameplay.
enum CharacterExpression {
  idle,
  happy,
  angry,
  suspicious,
  thinking,
  shocked,
  laughing,
  sad,
  confident,
  celebration,
}

extension CharacterExpressionInfo on CharacterExpression {
  String get assetKey => name;

  String get displayLabel {
    switch (this) {
      case CharacterExpression.idle:
        return 'Idle';
      case CharacterExpression.happy:
        return 'Happy';
      case CharacterExpression.angry:
        return 'Angry';
      case CharacterExpression.suspicious:
        return 'Suspicious';
      case CharacterExpression.thinking:
        return 'Thinking';
      case CharacterExpression.shocked:
        return 'Shocked';
      case CharacterExpression.laughing:
        return 'Laughing';
      case CharacterExpression.sad:
        return 'Sad';
      case CharacterExpression.confident:
        return 'Confident';
      case CharacterExpression.celebration:
        return 'Celebration';
    }
  }
}
