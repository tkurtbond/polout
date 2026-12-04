/* LoutLibc.c -- the C part of module LoutLibc (polout): what neither
   poc's runtime nor the po* libraries give polout (PLAN.md, "Design").

   - C's stdio, so that polout's files behave as lout's do: the same
     buffering, getc and ungetc, fseek and ftell on files and their
     failure on pipes (PLAN.md, upstream bug 2), standard input as a
     file, and every stream flushed by exit(), which a fatal error
     relies on, as lout's does (z28.c).
   - stat's modification time, which z03.c compares for a database's
     index and its data.
   - setlocale and strcoll, and z39.c's strcollcmp, which the database
     indexes are sorted with.
   - getenv, and the length and bytes of a C string (an argument or an
     environment variable), so that neither is cut short to fit a
     buffer, as poc's Args would.
   - z01.c's sscanf of -p's lengths, with C's float, so that the sizes
     are what lout's are.
   - a real rounded to a float's precision, through memory, which on
     32-bit x86 a real kept in an x87 register has more of (Float), and
     a longreal to a double's (Double).
   - z48.c's and z50.c's sin and cos, computed as the C computes them,
     in double and rounded to float, so that PDF's printed matrices and
     graphic expressions are lout's.
   - PostScript's sin, cos, atan, sqrt, exp, ln and log, and its cvs of
     a real, for LoutPS, computed as ghostscript computes them: in
     double, rounded to float, and cvs as printf's %g.

   A FILE * crosses as an address (SYSTEM.ADDRESS), text as the address
   of a string ending in 0X. Labelled LoutLibc.-<name>.

   New code for polout, under the GNU General Public License, version 3
   or later (COPYING). strcollcmp is translated from Basser Lout 3.41's
   z39.c, COPYRIGHT (C) 1991, 2023 Jeffrey H. Kingston, under the same
   licence. */

#include <locale.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>

#define NAME(n) __asm__("LoutLibc.-" n)

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

typedef int64_t length;

intptr_t loutlibc_stdin(void) NAME("stdin");
intptr_t loutlibc_stdout(void) NAME("stdout");
intptr_t loutlibc_stderr(void) NAME("stderr");
intptr_t loutlibc_fopen(const char *name, const char *mode) NAME("fopen");
intptr_t loutlibc_tmpfile(void) NAME("tmpfile");
int32_t loutlibc_fclose(intptr_t f) NAME("fclose");
int32_t loutlibc_fflush(intptr_t f) NAME("fflush");
int32_t loutlibc_getc(intptr_t f) NAME("getc");
int32_t loutlibc_ungetc(int32_t c, intptr_t f) NAME("ungetc");
int32_t loutlibc_putc(int32_t c, intptr_t f) NAME("putc");
length loutlibc_fread(char *buf, length pos, length len, intptr_t f) NAME("fread");
length loutlibc_fwrite(const char *buf, length pos, length len, intptr_t f) NAME("fwrite");
int32_t loutlibc_fseek(intptr_t f, int64_t offset, int32_t whence) NAME("fseek");
int64_t loutlibc_ftell(intptr_t f) NAME("ftell");
int32_t loutlibc_ferror(intptr_t f) NAME("ferror");
int32_t loutlibc_remove(const char *name) NAME("remove");
int32_t loutlibc_rename(const char *from, const char *to) NAME("rename");
int32_t loutlibc_mtime(const char *name, int64_t *t) NAME("mtime");
int32_t loutlibc_setmessages(void) NAME("setmessages");
int32_t loutlibc_setcollate(void) NAME("setcollate");
int32_t loutlibc_strcoll(const char *a, const char *b) NAME("strcoll");
int32_t loutlibc_strcollcmp(const char *a, const char *b) NAME("strcollcmp");
intptr_t loutlibc_getenv(const char *name) NAME("getenv");
int64_t loutlibc_cstrlen(intptr_t s) NAME("cstrlen");
void loutlibc_cstrcpy(char *buf, intptr_t s) NAME("cstrcpy");
int32_t loutlibc_plainlengths(const char *s, int32_t *w, int32_t *h,
	char *u1, char *u2) NAME("plainlengths");
int32_t loutlibc_scanfloat(const char *s, length pos, float *f)
	NAME("scanfloat");
int32_t loutlibc_scanfloatn(const char *s, length pos, float *f)
	NAME("scanfloatn");
float loutlibc_float(float x) NAME("float");
double loutlibc_double(double x) NAME("double");
float loutlibc_radians(int32_t t) NAME("radians");
float loutlibc_cos(float a) NAME("cos");
float loutlibc_sin(float a) NAME("sin");
float loutlibc_sindeg(float v) NAME("sindeg");
float loutlibc_cosdeg(float v) NAME("cosdeg");
float loutlibc_pssin(float d) NAME("pssin");
float loutlibc_pscos(float d) NAME("pscos");
float loutlibc_psatan(float num, float den) NAME("psatan");
float loutlibc_pssqrt(float x) NAME("pssqrt");
float loutlibc_psexp(float b, float e) NAME("psexp");
float loutlibc_psln(float x) NAME("psln");
float loutlibc_pslog(float x) NAME("pslog");
void loutlibc_psreal(float x, char *buf) NAME("psreal");

intptr_t loutlibc_stdin(void) { return (intptr_t)stdin; }
intptr_t loutlibc_stdout(void) { return (intptr_t)stdout; }
intptr_t loutlibc_stderr(void) { return (intptr_t)stderr; }

/* NULL (0) if it can't be opened */
intptr_t loutlibc_fopen(const char *name, const char *mode)
{
	return (intptr_t)fopen(name, mode);
}

/* NULL (0) if none can be made; removed when closed */
intptr_t loutlibc_tmpfile(void) { return (intptr_t)tmpfile(); }

int32_t loutlibc_fclose(intptr_t f) { return fclose((FILE *)f); }
int32_t loutlibc_fflush(intptr_t f) { return fflush((FILE *)f); }

/* the byte, 0..255, or -1 (EOF) */
int32_t loutlibc_getc(intptr_t f) { return getc((FILE *)f); }
int32_t loutlibc_ungetc(int32_t c, intptr_t f) { return ungetc(c, (FILE *)f); }
int32_t loutlibc_putc(int32_t c, intptr_t f) { return putc(c, (FILE *)f); }

length loutlibc_fread(char *buf, length pos, length len, intptr_t f)
{
	return (length)fread(buf + pos, 1, (size_t)len, (FILE *)f);
}

length loutlibc_fwrite(const char *buf, length pos, length len, intptr_t f)
{
	return (length)fwrite(buf + pos, 1, (size_t)len, (FILE *)f);
}

/* whence: 0, 1, 2 as SEEK_SET, SEEK_CUR, SEEK_END */
int32_t loutlibc_fseek(intptr_t f, int64_t offset, int32_t whence)
{
	int w = whence == 0 ? SEEK_SET : whence == 1 ? SEEK_CUR : SEEK_END;
	return fseek((FILE *)f, (long)offset, w);
}

int64_t loutlibc_ftell(intptr_t f) { return (int64_t)ftell((FILE *)f); }
int32_t loutlibc_ferror(intptr_t f) { return ferror((FILE *)f) != 0; }

int32_t loutlibc_remove(const char *name) { return remove(name); }
int32_t loutlibc_rename(const char *from, const char *to) { return rename(from, to); }

/* 0 and the time of the last change to the file's data in *t, or -1 */
int32_t loutlibc_mtime(const char *name, int64_t *t)
{
	struct stat st;

	if (stat(name, &st) != 0)
		return -1;
	*t = (int64_t)st.st_mtime;
	return 0;
}

/* z01.c's main, with LOCALE_ON: setlocale(LC_MESSAGES, ""); and its
   run, with UseCollate: setlocale(LC_COLLATE, ""). Only these: the
   numbers polout writes keep C's decimal point, whatever LC_ALL says.
   0 if it failed */
int32_t loutlibc_setmessages(void) { return setlocale(LC_MESSAGES, "") != NULL; }
int32_t loutlibc_setcollate(void) { return setlocale(LC_COLLATE, "") != NULL; }

int32_t loutlibc_strcoll(const char *a, const char *b) { return strcoll(a, b); }

/* z39.c's strcollcmp: a and b split by sscanf into three fields at tabs,
   compared field by field with strcoll, then whole with strcmp. The
   fields keep sscanf's meaning exactly: "%[^\t]" matches at least one
   byte, so an empty field ends the scan and leaves the fields after it
   empty, and the "\t" between fields skips any white space, tabs and
   spaces alike. The C's fields were MAX_BUFF (512) bytes, which a long
   line overran (PLAN.md, upstream bugs); here each has room for the
   whole line. */
int32_t loutlibc_strcollcmp(const char *a, const char *b)
{
	size_t na = strlen(a) + 1, nb = strlen(b) + 1;
	char *a1 = malloc(3 * na), *b1 = malloc(3 * nb);
	char *a2, *a3, *b2, *b3;
	int order;

	if (a1 == NULL || b1 == NULL) {
		fputs("polout: out of memory comparing index lines\n", stderr);
		exit(1);
	}
	a2 = a1 + na; a3 = a2 + na;
	b2 = b1 + nb; b3 = b2 + nb;
	a1[0] = a2[0] = a3[0] = '\0';
	sscanf(a, "%[^\t]\t%[^\t]\t%[^\t]", a1, a2, a3);
	b1[0] = b2[0] = b3[0] = '\0';
	sscanf(b, "%[^\t]\t%[^\t]\t%[^\t]", b1, b2, b3);
	order = strcoll(a1, b1);
	if (order == 0) {
		order = strcoll(a2, b2);
		if (order == 0) {
			order = strcoll(a3, b3);
			if (order == 0)
				order = strcmp(a, b);
		}
	}
	free(a1);
	free(b1);
	return order;
}

/* getenv(name), 0 if it isn't set */
intptr_t loutlibc_getenv(const char *name) { return (intptr_t)getenv(name); }

int64_t loutlibc_cstrlen(intptr_t s) { return (int64_t)strlen((const char *)s); }

/* buf has room for the string and its 0 */
void loutlibc_cstrcpy(char *buf, intptr_t s) { strcpy(buf, (const char *)s); }

/* z01.c's -p and -P: sscanf(s, "%f%c%f%c") and the number of fields it
   read, the units' letters in *u1 and *u2, and, for each length whose
   unit is c, i, p or m, the length times CM, IN, PT or EM, made an int
   as the C's assignment makes it, in *w and *h. A product an int can't
   hold (or NaN), which the C's conversion leaves undefined, makes the
   result -1. */
#define CM 567
#define IN 1440
#define PT 20
#define EM 120

static int scale(float len, char unit, int32_t *out)
{
	volatile float v;

	switch (unit) {
	case 'c': v = len * CM; break;
	case 'i': v = len * IN; break;
	case 'p': v = len * PT; break;
	case 'm': v = len * EM; break;
	default: return 1;
	}
	if (!(v > -2147483648.0f && v < 2147483648.0f))
		return 0;
	*out = (int32_t)v;
	return 1;
}

int32_t loutlibc_plainlengths(const char *s, int32_t *w, int32_t *h,
	char *u1, char *u2)
{
	float len1, len2;
	char c1, c2;
	int n = sscanf(s, "%f%c%f%c", &len1, &c1, &len2, &c2);

	if (n != 4)
		return n < 0 ? 0 : n;
	*u1 = c1;
	*u2 = c2;
	if (!scale(len1, c1, w) || !scale(len2, c2, h))
		return -1;
	return 4;
}

/* sscanf(s + pos, "%f", f), as z17 and others read a number: 1 if a
   number was read, into *f */
int32_t loutlibc_scanfloat(const char *s, length pos, float *f)
{
	return sscanf(s + pos, "%f", f) == 1;
}

/* sscanf(s + pos, "%f%n", f, &n), as z37 reads the AFM files' numbers
   one after another: n, how many characters were read, or 0 if no
   number was */
int32_t loutlibc_scanfloatn(const char *s, length pos, float *f)
{
	int n = 0;

	if (sscanf(s + pos, "%f%n", f, &n) != 1)
		return 0;
	return n;
}

/* x stored as a float and read back. A volatile store cannot be left
   out, inlined or not, so the result has a float's precision even on
   32-bit x86, whose x87 registers hold reals with more. */
float loutlibc_float(float x)
{
	volatile float v = x;
	return v;
}

/* x stored as a double and read back, as loutlibc_float */
double loutlibc_double(double x)
{
	volatile double v = x;
	return v;
}

/* z50.c's CoordRotate: t degrees in radians, (float) (t*M_PI/180.0) */
float loutlibc_radians(int32_t t)
{
	volatile float v = (float) ((double) t * M_PI / 180.0);
	return v;
}

/* z48.c's PDFPage_Rotate: (float) cos(a) and (float) sin(a) */
float loutlibc_cos(float a)
{
	volatile float v = (float) cos((double) a);
	return v;
}

float loutlibc_sin(float a)
{
	volatile float v = (float) sin((double) a);
	return v;
}

/* z48.c's PDFPage_EvalExpr: __sin and __cos of degrees */
float loutlibc_sindeg(float d)
{
	volatile float v = (float) sin((double) d * M_PI / 180.0);
	return v;
}

float loutlibc_cosdeg(float d)
{
	volatile float v = (float) cos((double) d * M_PI / 180.0);
	return v;
}

/* PostScript's sin and cos of degrees, as ghostscript's gs_sin_degrees
   and gs_cos_degrees: exact at multiples of 90, so that a rotation by
   them is exact */
static double sin_degrees(double d)
{
	double q = d / 90.0;
	if (q == floor(q) && fabs(q) < 1e9) {
		switch (((long) q % 4 + 4) % 4) {
		case 0: return 0.0;
		case 1: return 1.0;
		case 2: return 0.0;
		default: return -1.0;
		}
	}
	return sin(d * M_PI / 180.0);
}

float loutlibc_pssin(float d)
{
	volatile float v = (float) sin_degrees((double) d);
	return v;
}

float loutlibc_pscos(float d)
{
	volatile float v = (float) sin_degrees((double) d + 90.0);
	return v;
}

/* num den atan: the angle in degrees, from 0 to 360; both 0 is the
   caller's undefinedresult */
float loutlibc_psatan(float num, float den)
{
	double a = atan2((double) num, (double) den) * 180.0 / M_PI;
	volatile float v;
	if (a < 0) a += 360.0;
	v = (float) a;
	return v;
}

float loutlibc_pssqrt(float x)
{
	volatile float v = (float) sqrt((double) x);
	return v;
}

float loutlibc_psexp(float b, float e)
{
	volatile float v = (float) pow((double) b, (double) e);
	return v;
}

float loutlibc_psln(float x)
{
	volatile float v = (float) log((double) x);
	return v;
}

float loutlibc_pslog(float x)
{
	volatile float v = (float) log10((double) x);
	return v;
}

/* cvs of a real, as ghostscript writes it: %g, with ".0" after it if
   it has neither a point nor an exponent; buf holds at least 32 */
void loutlibc_psreal(float x, char *buf)
{
	if (x == 0) x = 0;  /* -0 is written as 0, as gs does */
	snprintf(buf, 32, "%g", (double) x);
	if (strchr(buf, '.') == NULL && strchr(buf, 'e') == NULL
	    && strchr(buf, 'n') == NULL && strchr(buf, 'i') == NULL)
		strcat(buf, ".0");
}
