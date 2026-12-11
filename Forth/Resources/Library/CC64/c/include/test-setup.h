/* EditForth stand-in for tests/e2e/test-setup-c64.h.
   Console output replaces the C64 Kernal. noconst is a real function
   that returns its argument, so the compiler cannot fold it. */

extern putc();
extern int noconst();

print(char *s)
{
  while(*s != 0)
     putc(*s++);
}

println(char *s)
{
  print(s); putc('\n');
}

char* itoa(int i)
{
  static char buffer[10];
  int n, d;
  if (i == -32768)
    return "-32768";
  n = 0;
  if (i < 0) {
    buffer[n++] = '-';
    i = -i;
  }
  if (i == 0) {
    buffer[n++] = '0';
  } else {
    d = 10000;
    while (d > i) { d /= 10; }
    while (d) {
      buffer[n++] = '0' + (i / d);
      i %= d;
      d /= 10;
    }
  }
  buffer[n] = 0;
  return buffer;
}

int failedAsserts = 0;

assertEq(int actual, int expected, char *message)
{
  if (actual != expected) {
    print("Assert failed: "); print(message);
    print(" Expected: "); print(itoa(expected));
    print(" Actual: "); println(itoa(actual));
    ++failedAsserts;
  }
}

assertTrue(int expression, char *message)
{
  if (!expression) {
    print("Assert failed: "); println(message);
    ++failedAsserts;
  }
}

evaluateAsserts() {
  if (failedAsserts) {
    print(itoa(failedAsserts));
    println(" assert(s) failed.");
  } else {
    println("No assert failed.");
  }
  failedAsserts = 0;
}
