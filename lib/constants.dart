import 'package:flutter/material.dart';

const Color primaryColor = Color(0xFFF67952);
const Color bgColor = Color(0xFFFBFBFD);

const double defaultPadding = 16.0;
const double defaultBorderRadius = 12.0;

// تُمرَّر القيم عبر --dart-define-from-file=.vscode/supabase.json.
// لا تُكتب مفاتيح الـ service_role هنا أو في Git.
const String SUPABASE_URL =
    String.fromEnvironment('SUPABASE_URL', defaultValue: '');
const String SUPABASE_ANON_KEY =
    String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
