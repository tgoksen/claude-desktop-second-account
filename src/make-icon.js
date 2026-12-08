// Draws a "2" badge on the Claude icon and saves it as a 1024px PNG.
// Usage: osascript -l JavaScript src/make-icon.js <input.icns> <output.png>
// The icon is generated locally at install time from your own copy of Claude;
// no Anthropic artwork is stored in this repository.
ObjC.import('AppKit');
function run(argv) {
  var src = $.NSImage.alloc.initWithContentsOfFile(argv[0]);
  var S = 1024;
  var rep = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
    null, S, S, 8, 4, true, false, $.NSDeviceRGBColorSpace, 0, 0);
  $.NSGraphicsContext.saveGraphicsState;
  $.NSGraphicsContext.setCurrentContext($.NSGraphicsContext.graphicsContextWithBitmapImageRep(rep));
  src.drawInRectFromRectOperationFraction($.NSMakeRect(0, 0, S, S), $.NSZeroRect, $.NSCompositingOperationSourceOver, 1.0);
  // Badge: dark circle in the bottom-right corner with a white "2"
  var d = 430, x = S - d - 40, y = 40;
  $.NSColor.colorWithSRGBRedGreenBlueAlpha(0.10, 0.10, 0.12, 1).setFill;
  $.NSBezierPath.bezierPathWithOvalInRect($.NSMakeRect(x, y, d, d)).fill;
  $.NSColor.whiteColor.setStroke;
  var ring = $.NSBezierPath.bezierPathWithOvalInRect($.NSMakeRect(x + 14, y + 14, d - 28, d - 28));
  ring.lineWidth = 22; ring.stroke;
  var font = $.NSFont.boldSystemFontOfSize(330);
  var attrs = $.NSMutableDictionary.alloc.init;
  attrs.setObjectForKey(font, $.NSFontAttributeName);
  attrs.setObjectForKey($.NSColor.whiteColor, $.NSForegroundColorAttributeName);
  var str = $.NSString.alloc.initWithString('2');
  var sz = str.sizeWithAttributes(attrs);
  str.drawAtPointWithAttributes($.NSMakePoint(x + (d - sz.width) / 2, y + (d - sz.height) / 2), attrs);
  $.NSGraphicsContext.restoreGraphicsState;
  var png = rep.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $());
  png.writeToFileAtomically(argv[1], true);
  return 'ok';
}
