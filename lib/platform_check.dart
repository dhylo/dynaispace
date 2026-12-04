// Platform detection helper.
import 'dart:io';

bool get isWindows => Platform.isWindows;
bool get isAndroid => Platform.isAndroid;
bool get isDesktop => isWindows;
