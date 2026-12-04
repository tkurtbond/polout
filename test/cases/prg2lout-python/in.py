#!/usr/bin/env python
"""A module docstring, with "quotes" and {braces}
over several lines."""
import sys
#@ @I { escaped into Lout }
def f(x, *args, **kw):	# a comment
    '''single-quoted triple'''
    s = 'it\'s' + "say \"hi\"" + r'\d+'
    return [x ** 2 for x in range(0x10) if x != 3.5e2 and not x is None]

class C(object):
	pass
@decorator
def g(): return lambda y: y // 2 % 3 >> 1 <= 4 @ 5
