/// A mailbox challenge response; the six-digit code is never returned by HTTP.
class EmailChallenge {
  const EmailChallenge(this.id, this.expiresInSeconds, this.retryAfterSeconds);
  final String id;
  final int expiresInSeconds, retryAfterSeconds;
}

/// Unverified user input. Only the server can accept it and mark an account verified.
class EmailProof {
  const EmailProof({
    required this.email,
    required this.challengeId,
    required this.code,
  });
  final String email, challengeId, code;
  Map<String, String> toJson() => {'challengeId': challengeId, 'code': code};
}
