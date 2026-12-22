#!/usr/bin/env python3
import argparse
import re
import urllib.parse

parser = argparse.ArgumentParser(description='Decode expired AWS console URLs')
parser.add_argument('url', metavar='URL', help='AWS console URL to decode')
args = parser.parse_args()
if not args.url.strip():
    parser.error('URL must not be empty')

URL = args.url.replace('https://signin.aws.amazon.com/signin?redirect_uri=', '')
URL = urllib.parse.unquote(URL)
while (re.search(r'hashArgs=?%', URL) is not None):
    URL = urllib.parse.unquote(URL)
URL = URL.split('&isauthcode')[0]
print(URL)
