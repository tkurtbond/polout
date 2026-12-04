package p;
/** A javadoc comment with @param tags */
public class Hello implements Runnable {
	// line comment
	private static final long N = 0xFFL + 1_000 + 3.0e10d;
	@Override public void run() { System.out.println("hi \"x\"\t" + 'c' + 'A'); }
	int f(int a) { return a >>> 2 != 0 ? a++ : --a; }
}
