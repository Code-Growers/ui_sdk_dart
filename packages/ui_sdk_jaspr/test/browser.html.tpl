<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>{{testName}}</title>
  <script>
    // Firefox requires a visible test frame for native focus to move.
    if (window.frameElement) {
      window.frameElement.style.visibility = 'visible';
      window.frameElement.focus();
      window.focus();
    }
  </script>
  {{testScript}}
  <script src="packages/test/dart.js"></script>
</head>
<body></body>
</html>
