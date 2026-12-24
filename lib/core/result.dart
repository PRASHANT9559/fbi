/// Cross-cutting result type for repository and service calls.
///
/// Mirrors the Kotlin `RepoResult` sealed class. A failure or not-ready answer
/// is data, not an exception: the UI must render it explicitly and never
/// fabricate a value.
library;

sealed class RepoResult<T> {
  const RepoResult();
}

class RepoSuccess<T> extends RepoResult<T> {
  const RepoSuccess(this.value);

  final T value;
}

class RepoFailure<T> extends RepoResult<T> {
  const RepoFailure(this.message);

  final String message;
}

class RepoNotReady<T> extends RepoResult<T> {
  const RepoNotReady();
}
