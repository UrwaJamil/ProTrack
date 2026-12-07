/** An error with an HTTP status and a short machine-readable code. */
class HttpError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

module.exports = { HttpError };
