#include <stdio.h>
/* A block comment, with "quotes" and {braces} and @Lout symbols */
// a line comment \ with a backslash
/*@ @I { escaped into Lout } @*/
//@ @B { escaped line }
static const char *s = "tab\there \"quoted\" \\ and\
 continued";
	char c = '\'', d = '\n', e = 'x';
int main(int argc, char **argv)
{	long x = 0x1Fl + 077 + 12.5e-3f + 1.;
	if (argc >= 2 && x != 0 || !x) x <<= 2; else x->y ... x?y:z;
		return sizeof(int) % 3 ^ ~x;	/* trailing	tab */
}

int f(void) { return '#' - "@" [0]; }
`unexpected backquote and $dollar
