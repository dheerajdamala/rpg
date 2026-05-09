String friendlyError(Object error) {
  final text = error.toString();
  if (text.contains('status code of 500')) {
    return 'Server error. Restart the backend and try again.';
  }
  if (text.contains('SocketException') || text.contains('Connection refused')) {
    return 'Cannot reach backend. Check Wi-Fi, PC IP, and server.';
  }
  if (text.contains('status code of 401')) {
    return 'Session expired. Please sign in again.';
  }
  return 'Something went wrong. Please try again.';
}
