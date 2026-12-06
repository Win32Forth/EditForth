/* emit-host.inc — thin GRAPHICS host for Emitter stand-alone runner.
 * Implements host_app_* slots 0–8 (AppOutputHost ABI), slot 9 (MS@ /
 * gettimeofday), slots 10–11 (malloc / free), slots 12–14 (BI-MUL /
 * BI-DIVMOD / BI-ISQRT), slot 15 (host_app_mouse), slot 16 (cblit),
 * slots 17–20 (APP-IMG-CHOOSE/LOAD/SIZE/RENDER),
 * slots 21–25 (APP-FILE-CHOOSE/SAVE-AS/PATH/SLURP/SPEW),
 * slot 26 (APP-SIZE?)/host_app_size — pending cols/rows after live resize,
 * slot 27 TIME&DATE / host_time_date (localtime_r → out[6]),
 * slot 28 CLIP! / 29 CLIP@ / 30 CWD@,
 * slot 31 SYSTEM (/bin/sh -c),
 * slot 32 MS / nanosleep,
 * slot 33 RESIZE / realloc.
 * Public domain.
 */
#import <Cocoa/Cocoa.h>
#include <stdlib.h>
#include <stdio.h>
#include <stdarg.h>
#include <string.h>
#include <unistd.h>
#include <math.h>
#include <sys/time.h>
#include <sys/wait.h>
#include <time.h>
#include <limits.h>
#include <errno.h>

enum { EMIT_COLS_MAX = 256, EMIT_ROWS_MAX = 128, EMIT_KEYCAP = 64 };

typedef int64_t (*emit_host_fn)(int64_t, int64_t);

/* Slots 0–37. Keep in step with reloc.fth #HOST-APP. */
#define EMIT_HOST_SLOTS 38

#include "emit-bi.inc"

static int emit_opened = 0;
static int emit_cols = 80, emit_rows = 25;
static char emit_app_name[256] = "64Emitter";
static uint8_t *emit_cells = NULL;
static int emit_cell_n = 0;
static uint8_t *emit_pix = NULL;
static int emit_pix_n = 0, emit_pix_w = 640, emit_pix_h = 400, emit_pix_stride = 80;
static int emit_pix_depth = 1; /* 1 | 8 | 32 */
static int emit_has_pix = 0;
static uint8_t *emit_bgra = NULL;
static int emit_bgra_n = 0;
static uint32_t emit_palette[256];
static int emit_palette_ready = 0;

static void emit_init_palette(void) {
  static const uint8_t rgb16[16][3] = {
    {0,0,0},{0,0,170},{0,170,0},{0,170,170},
    {170,0,0},{170,0,170},{170,85,0},{170,170,170},
    {85,85,85},{85,85,255},{85,255,85},{85,255,255},
    {255,85,85},{255,85,255},{255,255,85},{255,255,255}
  };
  int i, r, g, b, idx;
  if (emit_palette_ready) return;
  for (i = 0; i < 16; i++) {
    emit_palette[i] = (uint32_t)rgb16[i][2] | ((uint32_t)rgb16[i][1] << 8) |
                      ((uint32_t)rgb16[i][0] << 16) | 0xFF000000u;
  }
  idx = 16;
  for (r = 0; r < 6; r++)
    for (g = 0; g < 6; g++)
      for (b = 0; b < 6; b++) {
        uint8_t R = (uint8_t)(r * 51), G = (uint8_t)(g * 51), B = (uint8_t)(b * 51);
        emit_palette[idx++] = (uint32_t)B | ((uint32_t)G << 8) | ((uint32_t)R << 16) | 0xFF000000u;
      }
  for (i = 0; i < 24; i++) {
    uint8_t v = (uint8_t)(8 + i * 10);
    if (v > 255) v = 255;
    emit_palette[232 + i] = (uint32_t)v | ((uint32_t)v << 8) | ((uint32_t)v << 16) | 0xFF000000u;
  }
  emit_palette_ready = 1;
}
static int64_t emit_keys[EMIT_KEYCAP];
static int emit_kr = 0, emit_kw = 0;
static int64_t emit_mouse_x = 0, emit_mouse_y = 0, emit_mouse_buttons = 0;
/* Button bits seen since Forth last observed them. A down and an up can
 * land in one drain; without this the click disappears. */
static int64_t emit_mouse_sticky = 0;
static NSWindow *emit_window = nil;
static NSView *emit_view = nil;
static CGFloat emit_cw = 9.0, emit_ch = 16.0;
static int emit_headless = 0; /* set if --agent / EMIT_HEADLESS */
/* (APP-SIZE?): snap grid after live resize; Forth adopts via WINDOW-SIZE. */
static int emit_pending_cols = 80, emit_pending_rows = 25;
static int emit_size_dirty = 0;
static int emit_live_resizing = 0;

/* Decoded source image for (APP-IMG-*) — BGRA, top row first. */
static uint8_t *emit_img_bgra = NULL;
static int emit_img_w = 0, emit_img_h = 0, emit_img_n = 0;
/* Argv --image / drag-drop staged path; consumed by choose or take. */
static char emit_img_staged[PATH_MAX];
static int emit_img_staged_set = 0;

/* Staged UTF-8 path for (APP-FILE-*) — choose/save-as set; path/slurp/spew use. */
static char emit_file_staged[PATH_MAX];
static int emit_file_staged_set = 0;
/* One-shot: drag-drop arms choose to accept staged path without a panel. */
static int emit_file_open_once = 0;
/* Diagnostic: synthesize a chrome OPEN click after WINDOW (EMIT_FILE_AUTOOPEN=1). */
static int emit_file_autoopen = 0;
static int emit_file_autoopen_armed = 0;
static int emit_file_autoopen_phase = 0;

static void emit_img_clear(void) {
  free(emit_img_bgra);
  emit_img_bgra = NULL;
  emit_img_w = 0;
  emit_img_h = 0;
  emit_img_n = 0;
}

static void emit_img_stage_path(const char *path) {
  if (!path || !path[0]) {
    emit_img_staged_set = 0;
    emit_img_staged[0] = '\0';
    return;
  }
  strncpy(emit_img_staged, path, sizeof(emit_img_staged) - 1);
  emit_img_staged[sizeof(emit_img_staged) - 1] = '\0';
  emit_img_staged_set = 1;
}

static void emit_file_log(const char *fmt, ...) {
  FILE *lf = fopen("/tmp/emit-file.log", "a");
  if (!lf) return;
  va_list ap;
  va_start(ap, fmt);
  vfprintf(lf, fmt, ap);
  va_end(ap);
  fputc('\n', lf);
  fclose(lf);
  if (getenv("EMIT_DEBUG_FILE")) {
    va_start(ap, fmt);
    vfprintf(stderr, fmt, ap);
    va_end(ap);
    fputc('\n', stderr);
  }
}

static void emit_file_stage_path(const char *path) {
  if (!path || !path[0]) {
    emit_file_staged_set = 0;
    emit_file_staged[0] = '\0';
    emit_file_open_once = 0;
    return;
  }
  strncpy(emit_file_staged, path, sizeof(emit_file_staged) - 1);
  emit_file_staged[sizeof(emit_file_staged) - 1] = '\0';
  emit_file_staged_set = 1;
  emit_file_log("emit-file: staged %s", emit_file_staged);
}

static void emit_clear_mouse(void) {
  emit_mouse_x = 0;
  emit_mouse_y = 0;
  emit_mouse_buttons = 0;
  emit_mouse_sticky = 0;
}

static void emit_key_push(int64_t c) {
  int n = (emit_kw + 1) % EMIT_KEYCAP;
  if (n == emit_kr) return;
  emit_keys[emit_kw] = c;
  emit_kw = n;
}

static int64_t emit_key_pop(void) {
  if (emit_kr == emit_kw) return -1;
  int64_t c = emit_keys[emit_kr];
  emit_kr = (emit_kr + 1) % EMIT_KEYCAP;
  return c;
}

/* Same packing as AppOutputHost.mapKeyEvent. Unmodified arrows stay
   200/208/203/205. Shift=256, Command or Control=512, Option=1024.
   Esc is always 27. */
static int64_t emit_map_key(NSEvent *ev) {
  NSEventModifierFlags fl = [ev modifierFlags] & NSEventModifierFlagDeviceIndependentFlagsMask;
  int64_t mods = 0;
  if (fl & NSEventModifierFlagShift) mods |= 256;
  if (fl & (NSEventModifierFlagCommand | NSEventModifierFlagControl)) mods |= 512;
  if (fl & NSEventModifierFlagOption) mods |= 1024;
  if ([ev keyCode] == 53) return 0x1B;
  int64_t nav = -1;
  switch ([ev keyCode]) {
    case 123: nav = 203; break;
    case 124: nav = 205; break;
    case 125: nav = 208; break;
    case 126: nav = 200; break;
    case 115: nav = 199; break;
    case 119: nav = 207; break;
    case 116: nav = 201; break;
    case 121: nav = 209; break;
    case 117: nav = 212; break;
    case 114: nav = 213; break;
    default: break;
  }
  if (nav >= 0) return mods ? (nav | mods) : nav;
  int64_t base = -1;
  if ([ev keyCode] == 49) base = 0x20;
  else {
    NSString *chars = [ev charactersIgnoringModifiers];
    if (chars && [chars length] > 0) {
      unichar u = [chars characterAtIndex:0];
      if (u < 128) base = (int64_t)u;
    }
  }
  if (base < 0) return -1;
  if (base == 9) return mods ? (base | mods) : base;
  if (mods & (512 | 1024)) return base | mods;
  return base;
}

@interface EmitGridView : NSView
@end
@implementation EmitGridView
- (BOOL)acceptsFirstResponder { return YES; }
- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  for (NSTrackingArea *area in self.trackingAreas)
    [self removeTrackingArea:area];
  NSTrackingAreaOptions opts =
    NSTrackingActiveInKeyWindow | NSTrackingMouseMoved |
    NSTrackingInVisibleRect | NSTrackingEnabledDuringMouseDrag;
  [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:self.bounds
                                                     options:opts
                                                       owner:self
                                                    userInfo:nil]];
}
/* Map AppKit view point → Forth PLOT coords (origin bottom-left). */
- (void)reportMouse:(NSEvent *)ev {
  int pw = emit_has_pix ? (emit_pix_w > 0 ? emit_pix_w : 640) : 640;
  int ph = emit_has_pix ? (emit_pix_h > 0 ? emit_pix_h : 400) : 400;
  CGFloat dw = fmax(1, self.bounds.size.width - 8);
  CGFloat dh = fmax(1, self.bounds.size.height - 8);
  CGFloat sx = dw / (CGFloat)pw;
  CGFloat sy = dh / (CGFloat)ph;
  NSPoint local = [self convertPoint:ev.locationInWindow fromView:nil];
  int x = (int)floor((local.x - 4) / sx);
  int y = (int)floor((local.y - 4) / sy);
  if (x < 0) x = 0;
  if (y < 0) y = 0;
  if (x >= pw) x = pw - 1;
  if (y >= ph) y = ph - 1;
  /* NSEvent.pressedMouseButtons: bit0 left, bit1 right, bit2 middle. */
  emit_mouse_x = x;
  emit_mouse_y = y;
  emit_mouse_buttons = (int64_t)([NSEvent pressedMouseButtons] & 0x7);
  if (emit_mouse_buttons)
    emit_mouse_sticky |= emit_mouse_buttons;
}
- (void)drawRect:(NSRect)dirty {
  [[NSColor blackColor] setFill];
  NSRectFill(self.bounds);
  /* Match AppOutputHost.makePixelCGImage: never invent a CGImage wider/taller
   * than the last cblit buffer — that shears TRUECOLOR into diagonals. */
  if (emit_has_pix && emit_pix && emit_pix_w > 0 && emit_pix_h > 0) {
    int need = emit_pix_w * emit_pix_h * 4;
    int buf_ok = 0;
    int x, y, i, n;
    uint8_t *d;
    CGColorSpaceRef cs;
    CGDataProviderRef prov;
    CGImageRef img;
    CGContextRef ctx;
    if (emit_pix_depth == 32)
      buf_ok = (emit_pix_n >= need);
    else if (emit_pix_depth == 8)
      buf_ok = (emit_pix_n >= emit_pix_w * emit_pix_h);
    else
      buf_ok = (emit_pix_n >= emit_pix_stride * emit_pix_h);
    if (buf_ok) {
    emit_init_palette();
    if (!emit_bgra || emit_bgra_n < need) {
      free(emit_bgra);
      emit_bgra = (uint8_t *)malloc((size_t)need);
      emit_bgra_n = need;
    }
    d = emit_bgra;
    if (emit_pix_depth == 8) {
      n = emit_pix_w * emit_pix_h;
      for (i = 0; i < n; i++) {
        uint32_t c = emit_palette[emit_pix[i]];
        d[i * 4] = (uint8_t)(c & 0xFF);
        d[i * 4 + 1] = (uint8_t)((c >> 8) & 0xFF);
        d[i * 4 + 2] = (uint8_t)((c >> 16) & 0xFF);
        d[i * 4 + 3] = 0xFF;
      }
    } else if (emit_pix_depth == 32) {
      memcpy(d, emit_pix, (size_t)need);
      for (i = 3; i < need; i += 4) if (d[i] == 0) d[i] = 0xFF;
    } else {
      for (y = 0; y < emit_pix_h; y++) {
        int row = y * emit_pix_stride;
        for (x = 0; x < emit_pix_w; x++) {
          int o = (y * emit_pix_w + x) * 4;
          if (emit_pix[row + (x >> 3)] & (1u << (x & 7))) {
            d[o] = 178; d[o + 1] = 255; d[o + 2] = 178; d[o + 3] = 255;
          } else {
            d[o] = 0; d[o + 1] = 0; d[o + 2] = 0; d[o + 3] = 255;
          }
        }
      }
    }
    cs = CGColorSpaceCreateDeviceRGB();
    prov = CGDataProviderCreateWithData(NULL, d, (size_t)need, NULL);
    img = CGImageCreate(emit_pix_w, emit_pix_h, 8, 32, emit_pix_w * 4, cs,
                        kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst,
                        prov, NULL, false, kCGRenderingIntentDefault);
    ctx = [[NSGraphicsContext currentContext] CGContext];
    if (ctx && img) {
      CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
      CGContextDrawImage(ctx, CGRectMake(4, 4, self.bounds.size.width - 8,
                                         self.bounds.size.height - 8), img);
    }
    if (img) CGImageRelease(img);
    if (prov) CGDataProviderRelease(prov);
    if (cs) CGColorSpaceRelease(cs);
    }
  }
  if (!emit_cells) return;
  NSFont *font = [NSFont monospacedSystemFontOfSize:emit_ch - 2 weight:NSFontWeightRegular];
  NSColor *classicGreen =
      [NSColor colorWithCalibratedRed:0.7 green:1.0 blue:0.7 alpha:1];
  for (int y = 0; y < emit_rows; y++) {
    for (int x = 0; x < emit_cols; x++) {
      uint8_t ch = emit_cells[y * emit_cols + x];
      if (ch == 32) continue;
      NSString *s;
      if (ch == 219) s = @"\u2588";
      else if (ch < 32 || ch > 126) s = @"?";
      else s = [NSString stringWithFormat:@"%c", (char)ch];
      /* COLOR8: black on light paper, white on dark (reverse-video caret).
       * Sample Forth pixel grid (G-PX×G-PY), not view font metrics. */
      NSColor *fg = classicGreen;
      if (emit_has_pix && emit_pix_depth == 8 && emit_pix &&
          emit_cols > 0 && emit_rows > 0) {
        int cell_px = emit_pix_w / emit_cols;
        int cell_py = emit_pix_h / emit_rows;
        if (cell_px < 1) cell_px = 1;
        if (cell_py < 1) cell_py = 1;
        int ix = x * cell_px + cell_px / 2;
        int iy = y * cell_py + cell_py / 2;
        if (ix < 0) ix = 0;
        if (iy < 0) iy = 0;
        if (ix >= emit_pix_w) ix = emit_pix_w - 1;
        if (iy >= emit_pix_h) iy = emit_pix_h - 1;
        int idx = emit_pix[iy * emit_pix_w + ix];
        fg = (idx < 8) ? [NSColor whiteColor] : [NSColor blackColor];
      }
      NSDictionary *attrs = @{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: fg
      };
      [s drawAtPoint:NSMakePoint(x * emit_cw + 4, (emit_rows - 1 - y) * emit_ch + 4)
      withAttributes:attrs];
    }
  }
}
- (void)keyDown:(NSEvent *)ev {
  int64_t c = emit_map_key(ev);
  if (c >= 0) emit_key_push(c);
}
- (void)mouseDown:(NSEvent *)ev {
  [self.window makeFirstResponder:self];
  [self reportMouse:ev];
}
- (void)mouseDragged:(NSEvent *)ev { [self reportMouse:ev]; }
- (void)mouseUp:(NSEvent *)ev { [self reportMouse:ev]; }
- (void)rightMouseDown:(NSEvent *)ev {
  [self.window makeFirstResponder:self];
  [self reportMouse:ev];
}
- (void)rightMouseDragged:(NSEvent *)ev { [self reportMouse:ev]; }
- (void)rightMouseUp:(NSEvent *)ev { [self reportMouse:ev]; }
- (void)otherMouseDown:(NSEvent *)ev {
  [self.window makeFirstResponder:self];
  [self reportMouse:ev];
}
- (void)otherMouseDragged:(NSEvent *)ev { [self reportMouse:ev]; }
- (void)otherMouseUp:(NSEvent *)ev { [self reportMouse:ev]; }
- (void)mouseMoved:(NSEvent *)ev { [self reportMouse:ev]; }
- (void)scrollWheel:(NSEvent *)ev {
  /* Map wheel to viewport scroll keys: 210=up, 211=down (EDIT64 ED-K-SCR*). */
  CGFloat dy = ev.scrollingDeltaY;
  if (dy == 0 && ev.hasPreciseScrollingDeltas)
    return;
  int steps = 1;
  if (ev.hasPreciseScrollingDeltas) {
    steps = (int)(fabs(dy) / 4.0);
    if (steps < 1) steps = 1;
    if (steps > 3) steps = 3;
  } else {
    steps = (int)fabs(dy);
    if (steps < 1) steps = 1;
    if (steps > 3) steps = 3;
  }
  int64_t code = (dy > 0) ? 210 : 211;
  for (int i = 0; i < steps; i++)
    emit_key_push(code);
}
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender {
  NSPasteboard *pb = [sender draggingPasteboard];
  NSArray<NSURL *> *urls = [pb readObjectsForClasses:@[[NSURL class]]
                                            options:@{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }];
  return urls.count > 0 ? NSDragOperationCopy : NSDragOperationNone;
}
- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender {
  NSPasteboard *pb = [sender draggingPasteboard];
  NSArray<NSURL *> *urls = [pb readObjectsForClasses:@[[NSURL class]]
                                            options:@{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }];
  if (urls.count < 1) return NO;
  emit_img_stage_path(urls[0].path.UTF8String);
  emit_file_stage_path(urls[0].path.UTF8String);
  emit_file_open_once = 1;
  return YES;
}
@end

@interface EmitWinDelegate : NSObject <NSWindowDelegate>
@end
@implementation EmitWinDelegate
- (void)windowWillStartLiveResize:(NSNotification *)n {
  (void)n;
  emit_live_resizing = 1;
}
- (void)windowDidResize:(NSNotification *)n {
  (void)n;
  [emit_view setNeedsDisplay:YES];
}
- (void)windowDidEndLiveResize:(NSNotification *)n {
  (void)n;
  emit_live_resizing = 0;
  if (!emit_view) return;
  CGFloat innerW = fmax(1.0, emit_view.bounds.size.width - 8.0);
  CGFloat innerH = fmax(1.0, emit_view.bounds.size.height - 8.0);
  int c = (int)(innerW / emit_cw);
  int r = (int)(innerH / emit_ch);
  if (c < 40) c = 40;
  if (c > EMIT_COLS_MAX) c = EMIT_COLS_MAX;
  if (r < 12) r = 12;
  if (r > EMIT_ROWS_MAX) r = EMIT_ROWS_MAX;
  if (c != emit_pending_cols || r != emit_pending_rows) {
    emit_pending_cols = c;
    emit_pending_rows = r;
    emit_size_dirty = 1;
  }
  [emit_view setNeedsDisplay:YES];
}
- (BOOL)windowShouldClose:(NSWindow *)sender {
  (void)sender;
  emit_opened = 0;
  emit_key_push(0x1B);
  emit_clear_mouse();
  emit_window = nil;
  emit_view = nil;
  /* ITC may have already returned; stop [NSApp run] so the process exits.
   * stop: alone often sits until the next event — post a wake-up. */
  if (NSApp) {
    [NSApp stop:nil];
    NSEvent *wake = [NSEvent otherEventWithType:NSEventTypeApplicationDefined
                                       location:NSZeroPoint
                                  modifierFlags:0
                                      timestamp:0
                                   windowNumber:0
                                        context:nil
                                        subtype:0
                                          data1:0
                                          data2:0];
    [NSApp postEvent:wake atStart:YES];
  }
  return YES;
}
@end

static EmitWinDelegate *emit_delegate = nil;

static void emit_ensure_app(void) {
  if (NSApp) return;
  [NSApplication sharedApplication];
  [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
}

/* ITC runs on the main thread before [NSApp run]; dispatch_sync(main) deadlocks. */
static void emit_on_main_sync(void (^block)(void)) {
  if ([NSThread isMainThread])
    block();
  else
    dispatch_sync(dispatch_get_main_queue(), block);
}

static int64_t host_app_open(int64_t cols, int64_t rows) {
  if (emit_headless) return -1;
  if (cols < 1) cols = 80;
  if (rows < 1) rows = 25;
  if (cols > EMIT_COLS_MAX) cols = EMIT_COLS_MAX;
  if (rows > EMIT_ROWS_MAX) rows = EMIT_ROWS_MAX;
  emit_cols = (int)cols;
  emit_rows = (int)rows;
  emit_pending_cols = emit_cols;
  emit_pending_rows = emit_rows;
  emit_size_dirty = 0;
  /* Do not touch emit_pix_w/h here. AppOutputHost keeps pixW/pixH at the
   * last cblit size; bumping them before the buffer grows makes drawRect
   * build a wide CGImage from a narrow buffer (TV diagonal shear). cblit
   * sets emit_pix_* from emit_cols/rows when Forth PREFRESHes. */
  emit_cell_n = emit_cols * emit_rows;
  free(emit_cells);
  emit_cells = (uint8_t *)malloc((size_t)emit_cell_n);
  if (emit_cells) memset(emit_cells, 32, (size_t)emit_cell_n);
  emit_on_main_sync(^{
    emit_ensure_app();
    NSFont *font = [NSFont monospacedSystemFontOfSize:14 weight:NSFontWeightRegular];
    emit_ch = font.ascender - font.descender + 2;
    emit_cw = [@"M" sizeWithAttributes:@{NSFontAttributeName: font}].width;
    if (emit_cw < 1) emit_cw = 9;
    if (emit_ch < 1) emit_ch = 16;
    CGFloat cw = emit_cols * emit_cw + 8;
    CGFloat ch = emit_rows * emit_ch + 8;
    if (!emit_delegate) emit_delegate = [EmitWinDelegate new];
    if (!emit_window) {
      emit_window = [[NSWindow alloc]
        initWithContentRect:NSMakeRect(100, 80, cw, ch)
        styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                   NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable)
        backing:NSBackingStoreBuffered defer:NO];
      emit_view = [[EmitGridView alloc] initWithFrame:NSMakeRect(0, 0, cw, ch)];
      emit_view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
      [emit_view registerForDraggedTypes:@[ NSPasteboardTypeFileURL ]];
      emit_window.contentView = emit_view;
      emit_window.delegate = emit_delegate;
      emit_window.contentMinSize = NSMakeSize(160, 100);
    } else if (!emit_live_resizing) {
      /* Forth asked for a new cell grid (adopt after drag) — snap content. */
      [emit_window setContentSize:NSMakeSize(cw, ch)];
      emit_view.frame = NSMakeRect(0, 0, cw, ch);
    }
    emit_window.title = [NSString stringWithUTF8String:emit_app_name];
    [emit_window makeKeyAndOrderFront:nil];
    [emit_window makeFirstResponder:emit_view];
    [NSApp activateIgnoringOtherApps:YES];
    /* Drop stale ESC from a prior WINDOW-OFF so a later KEY waits. */
    emit_kr = emit_kw = 0;
    emit_clear_mouse();
    emit_opened = 1;
    if (emit_file_autoopen) {
      emit_file_autoopen_armed = 1;
      emit_file_autoopen_phase = 0;
      emit_file_log("emit-file: autoopen armed after WINDOW");
    }
    [emit_view setNeedsDisplay:YES];
  });
  return 0;
}

static int64_t host_app_close(int64_t a, int64_t b) {
  (void)a; (void)b;
  /* Clear flag sync so main() does not enter [NSApp run] after WINDOW-OFF. */
  emit_opened = 0;
  emit_key_push(0x1B);
  emit_kr = emit_kw = 0;
  emit_clear_mouse();
  emit_on_main_sync(^{
    [emit_window orderOut:nil];
    emit_window = nil;
    emit_view = nil;
  });
  return 0;
}

static int64_t host_app_blit(int64_t addr, int64_t nbytes) {
  if (!emit_opened || !addr || nbytes <= 0 || !emit_cells) return 0;
  int n = (int)nbytes;
  if (n > emit_cell_n) n = emit_cell_n;
  memcpy(emit_cells, (const void *)(uintptr_t)addr, (size_t)n);
  dispatch_async(dispatch_get_main_queue(), ^{
    [emit_view setNeedsDisplay:YES];
    [emit_window displayIfNeeded];
  });
  return 0;
}

static int64_t host_app_cblit_depth(int64_t addr, int64_t nbytes, int64_t depth) {
  int d, stride, need, n, w, h;
  if (!emit_opened || !addr || nbytes <= 0) return 0;
  /* Match Forth G-PX×G-PY = cols×8 by rows×16 (AppOutputHost forthPixW/H).
   * Stale emit_pix_w/h after WINDOW-SIZE adopt shears TRUECOLOR into diagonals. */
  w = emit_cols * 8;
  h = emit_rows * 16;
  if (w < 1) w = 1;
  if (h < 1) h = 1;
  emit_pix_w = w;
  emit_pix_h = h;
  if (depth == 8) {
    d = 8; stride = w; need = w * h;
  } else if (depth == 32) {
    d = 32; stride = w * 4; need = w * h * 4;
  } else {
    d = 1; stride = (w + 7) / 8; need = stride * h;
  }
  /* Cap: 384×192 cells × 8×16 × 4 = 36 MiB truecolor. */
  if (need <= 0 || need > 36 * 1024 * 1024) return 0;
  if (!emit_pix || emit_pix_n < need) {
    free(emit_pix);
    emit_pix = (uint8_t *)malloc((size_t)need);
    emit_pix_n = need;
  }
  n = (int)nbytes;
  if (n > need) n = need;
  memcpy(emit_pix, (const void *)(uintptr_t)addr, (size_t)n);
  if (n < need) memset(emit_pix + n, 0, (size_t)(need - n));
  if (getenv("EMIT_DEBUG")) {
    static int emit_pix_saw;
    int nz = 0;
    for (int i = 0; i < n; i++) if (emit_pix[i]) nz++;
    if (!emit_pix_saw || (nz > 0 && emit_pix_saw == 1)) {
      fprintf(stderr, "cblit depth %lld bytes %d nonzero %d\n",
              (long long)depth, n, nz);
      emit_pix_saw = nz > 0 ? 2 : 1;
    }
  }
  emit_pix_depth = d;
  emit_pix_stride = stride;
  emit_has_pix = 1;
  dispatch_async(dispatch_get_main_queue(), ^{
    [emit_view setNeedsDisplay:YES];
    [emit_window displayIfNeeded];
  });
  return 0;
}

static int64_t host_app_pblit(int64_t addr, int64_t nbytes) {
  return host_app_cblit_depth(addr, nbytes, 1);
}

/* Slot 16: (APP-CBLIT) bl _host_app_cblit — x0=addr, x1=nbytes, x2=depth. */
__attribute__((noinline, optnone))
static int64_t host_app_cblit_slot(int64_t addr, int64_t nbytes) {
  int64_t depth;
  __asm__ volatile("mov %0, x2" : "=r"(depth));
  return host_app_cblit_depth(addr, nbytes, depth);
}

/* ITC owns the main thread before [NSApp run]; drain events so KEY works. */
static void emit_pump_events(NSTimeInterval timeout) {
  if (emit_headless || !NSApp) return;
  NSDate *until = [NSDate dateWithTimeIntervalSinceNow:timeout];
  for (;;) {
    NSEvent *ev = [NSApp nextEventMatchingMask:NSEventMaskAny
                                     untilDate:until
                                        inMode:NSDefaultRunLoopMode
                                       dequeue:YES];
    if (!ev) break;
    [NSApp sendEvent:ev];
  }
}

/* Drive ED-HIT-CHROME OPEN once: pixel (col 14, top chrome row). */
static void emit_file_autoopen_tick(void) {
  int pw, ph;
  if (!emit_file_autoopen || !emit_file_autoopen_armed || !emit_opened)
    return;
  pw = emit_has_pix ? (emit_pix_w > 0 ? emit_pix_w : emit_cols * 8)
                    : emit_cols * 8;
  ph = emit_has_pix ? (emit_pix_h > 0 ? emit_pix_h : emit_rows * 16)
                    : emit_rows * 16;
  /* OPEN label starts near col 12; hit col 14 center. Y near top of G-PY. */
  emit_mouse_x = 14 * 8 + 4;
  emit_mouse_y = ph - 8;
  if (emit_file_autoopen_phase == 0) {
    emit_mouse_buttons = 1;
    emit_file_autoopen_phase = 1;
    emit_file_log("emit-file: autoopen click down x=%lld y=%lld pw=%d ph=%d",
                  (long long)emit_mouse_x, (long long)emit_mouse_y, pw, ph);
  } else if (emit_file_autoopen_phase == 1) {
    /* Keep button down one more tick so ED-HANDLE-MOUSE sees it. */
    emit_mouse_buttons = 1;
    emit_file_autoopen_phase = 2;
  } else {
    emit_mouse_buttons = 0;
    emit_file_autoopen_armed = 0;
    emit_file_autoopen = 0;
    emit_file_log("emit-file: autoopen click up");
  }
}

static int64_t host_app_keyq(int64_t a, int64_t b) {
  (void)a; (void)b;
  emit_pump_events(0.001);
  emit_file_autoopen_tick();
  if (emit_kr == emit_kw) return 0;
  return -1;
}

/*
 * Wait for a graphics-window key (interactive host_app_key semantics).
 * GRAPHICS KEY also loops on −1:
 *   BEGIN (APP-KEY) DUP 0< WHILE DROP (APP-PUMP) REPEAT
 * Blocking here means even a single (APP-KEY) call waits; returning −1 on
 * empty still works with that Forth loop. Headless: ESC once.
 * Do not map !emit_opened → ESC (WINDOW-OFF clears the flag after KEY).
 */
static int64_t host_app_key(int64_t a, int64_t b) {
  (void)a; (void)b;
  if (emit_headless)
    return 0x1B;
  for (;;) {
    emit_pump_events(0.05);
    int64_t k = emit_key_pop();
    if (k >= 0)
      return k;
  }
}

static int64_t host_app_name(int64_t addr, int64_t nbytes) {
  if (addr && nbytes > 0) {
    size_t n = (size_t)nbytes;
    if (n > sizeof emit_app_name - 1) n = sizeof emit_app_name - 1;
    memcpy(emit_app_name, (const void *)(uintptr_t)addr, n);
    emit_app_name[n] = 0;
  }
  dispatch_async(dispatch_get_main_queue(), ^{
    if (emit_window)
      emit_window.title = [NSString stringWithUTF8String:emit_app_name];
  });
  return 0;
}

static int64_t host_app_tone(int64_t freq, int64_t dur) {
  (void)freq;
  int tenths = (int)dur;
  if (tenths < 0) tenths = 0;
  if (tenths > 50) tenths = 50;
  if (tenths == 0) return 0;
  dispatch_async(dispatch_get_main_queue(), ^{ NSBeep(); });
  usleep((useconds_t)(tenths * 100000));
  return 0;
}

static int64_t host_app_pump(int64_t a, int64_t b) {
  (void)a; (void)b;
  emit_pump_events(0.01);
  emit_file_autoopen_tick();
  if (emit_headless) usleep(10000);
  return 0;
}

/* Slot 9: C ABI match for MS@'s bl _gettimeofday (x0=timeval*, x1=tz*). */
static int64_t host_ms_gettimeofday(int64_t tv, int64_t tz) {
  return (int64_t)gettimeofday((struct timeval *)(uintptr_t)tv,
                               (struct timezone *)(uintptr_t)tz);
}

/* Slot 10: ALLOCATE's bl _malloc (x0=size). Returns pointer or 0. */
static int64_t host_malloc(int64_t sz, int64_t unused) {
  (void)unused;
  if (sz <= 0) return 0;
  return (int64_t)(uintptr_t)malloc((size_t)sz);
}

/* Slot 11: FREE's bl _free (x0=ptr). */
static int64_t host_free(int64_t ptr, int64_t unused) {
  (void)unused;
  free((void *)(uintptr_t)ptr);
  return 0;
}

/* Slot 33: RESIZE's bl _realloc (x0=ptr, x1=size). Kernel bumps 0 to 1. */
static int64_t host_realloc(int64_t ptr, int64_t sz) {
  return (int64_t)(uintptr_t)realloc((void *)(uintptr_t)ptr, (size_t)sz);
}

/* Slots 12–14: BI hooks. Forth leaves a,b,r / num,den,quot,rem / a,r in
 * x0..x3 then BLR into the veneer. emit_host_fn is (x0,x1) only — capture
 * x2/x3 before any C prologue can clobber them (-O2). */
__attribute__((noinline, optnone))
static int64_t host_bi_mul_slot(int64_t a, int64_t b) {
  int64_t r;
  __asm__ volatile("mov %0, x2" : "=r"(r));
  emit_bi_mul(a, b, r);
  return 0;
}
__attribute__((noinline, optnone))
static int64_t host_bi_divmod_slot(int64_t num, int64_t den) {
  int64_t quot, rem;
  __asm__ volatile("mov %0, x2\n\tmov %1, x3" : "=r"(quot), "=r"(rem));
  emit_bi_divmod(num, den, quot, rem);
  return 0;
}
__attribute__((noinline, optnone))
static int64_t host_bi_isqrt_slot(int64_t a, int64_t r) {
  emit_bi_isqrt(a, r);
  return 0;
}

/* Slot 15: (APP-MOUSE) bl _host_app_mouse — x0=&x, x1=&y, x2=&buttons.
 * Capture x2 before the C prologue can clobber it (same pattern as BI). */
static void host_app_mouse(int64_t *x, int64_t *y, int64_t *buttons) {
  int64_t b;
  if (emit_headless || !emit_opened) {
    if (x) *x = 0;
    if (y) *y = 0;
    if (buttons) *buttons = 0;
    return;
  }
  /* PAUSE does not pump. CE-UP loops on (APP-MOUSE) until the button
   * is up, so a click never delivers mouse-up and the main thread
   * beachballs. Drain first. Timeout 0 only takes events already queued. */
  emit_pump_events(0);
  b = emit_mouse_buttons;
  if (b)
    emit_mouse_sticky = 0;
  else if (emit_mouse_sticky) {
    b = emit_mouse_sticky;
    emit_mouse_sticky = 0;
  }
  if (x) *x = emit_mouse_x;
  if (y) *y = emit_mouse_y;
  if (buttons) *buttons = b;
}

__attribute__((noinline, optnone))
static int64_t host_app_mouse_slot(int64_t x_ptr, int64_t y_ptr) {
  int64_t buttons_ptr;
  __asm__ volatile("mov %0, x2" : "=r"(buttons_ptr));
  host_app_mouse((int64_t *)(uintptr_t)x_ptr,
                 (int64_t *)(uintptr_t)y_ptr,
                 (int64_t *)(uintptr_t)buttons_ptr);
  return 0;
}

/* --- Image viewer (slots 17–20): NSImage decode → BGRA sample --- */

static int64_t emit_img_ingest_nsimage(NSImage *image) {
  if (!image) return -2;
  NSSize sz = image.size;
  int w = (int)lround(sz.width);
  int h = (int)lround(sz.height);
  if (w < 1 || h < 1) return -2;
  /* Cap absurd sizes (viewer only samples into 640×400). */
  if (w > 8192) w = 8192;
  if (h > 8192) h = 8192;
  int need = w * h * 4;
  uint8_t *buf = (uint8_t *)malloc((size_t)need);
  if (!buf) return -2;
  memset(buf, 0, (size_t)need);
  CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
  CGContextRef ctx = CGBitmapContextCreate(
      buf, (size_t)w, (size_t)h, 8, (size_t)w * 4, cs,
      kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst);
  if (!ctx) {
    if (cs) CGColorSpaceRelease(cs);
    free(buf);
    return -2;
  }
  CGContextSetInterpolationQuality(ctx, kCGInterpolationNone);
  NSGraphicsContext *prev = [NSGraphicsContext currentContext];
  NSGraphicsContext *ngc =
      [NSGraphicsContext graphicsContextWithCGContext:ctx flipped:NO];
  [NSGraphicsContext setCurrentContext:ngc];
  [[NSColor blackColor] setFill];
  NSRectFill(NSMakeRect(0, 0, w, h));
  [image drawInRect:NSMakeRect(0, 0, w, h)
           fromRect:NSZeroRect
          operation:NSCompositingOperationCopy
           fraction:1.0
     respectFlipped:YES
              hints:nil];
  [NSGraphicsContext setCurrentContext:prev];
  CGContextRelease(ctx);
  if (cs) CGColorSpaceRelease(cs);
  emit_img_clear();
  emit_img_bgra = buf;
  emit_img_w = w;
  emit_img_h = h;
  emit_img_n = need;
  return 0;
}

static int64_t emit_img_load_path(const char *path) {
  if (!path || !path[0]) return -2;
  @autoreleasepool {
    NSImage *image = [[NSImage alloc] initWithContentsOfFile:@(path)];
    if (!image) {
      emit_img_clear();
      return -2;
    }
    return emit_img_ingest_nsimage(image);
  }
}

static int64_t host_app_img_load(int64_t addr, int64_t nbytes) {
  if (!addr || nbytes <= 0) return -2;
  size_t n = (size_t)nbytes;
  if (n > 4096) n = 4096;
  char path[4097];
  memcpy(path, (const void *)(uintptr_t)addr, n);
  path[n] = '\0';
  /* Trim trailing whitespace/newlines. */
  while (n > 0 && (path[n - 1] == ' ' || path[n - 1] == '\n' ||
                   path[n - 1] == '\r' || path[n - 1] == '\t')) {
    path[--n] = '\0';
  }
  return emit_img_load_path(path);
}

static int64_t host_app_img_choose(int64_t a, int64_t b) {
  (void)a;
  (void)b;
  if (emit_headless) return -1;
  /* Prefer staged argv / drag-drop path once. */
  if (emit_img_staged_set) {
    char staged[PATH_MAX];
    strncpy(staged, emit_img_staged, sizeof(staged) - 1);
    staged[sizeof(staged) - 1] = '\0';
    emit_img_staged_set = 0;
    emit_img_staged[0] = '\0';
    return emit_img_load_path(staged);
  }
  __block int64_t ior = -1;
  emit_on_main_sync(^{
    emit_ensure_app();
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.title = @"Open Image";
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    panel.allowsMultipleSelection = NO;
    /* Any file; NSImage load fails → ior -2 (avoids deprecated allowedFileTypes). */
    NSModalResponse resp;
    if (emit_window) {
      __block NSModalResponse r = NSModalResponseCancel;
      dispatch_semaphore_t sem = dispatch_semaphore_create(0);
      [panel beginSheetModalForWindow:emit_window
                    completionHandler:^(NSModalResponse result) {
                      r = result;
                      dispatch_semaphore_signal(sem);
                    }];
      while (dispatch_semaphore_wait(sem, DISPATCH_TIME_NOW) != 0) {
        emit_pump_events(0.05);
      }
      resp = r;
    } else {
      resp = [panel runModal];
    }
    if (resp != NSModalResponseOK || !panel.URL) {
      ior = -1;
      return;
    }
    ior = emit_img_load_path(panel.URL.path.UTF8String);
  });
  return ior;
}

static void host_app_img_size(int64_t *w, int64_t *h) {
  if (w) *w = (int64_t)emit_img_w;
  if (h) *h = (int64_t)emit_img_h;
}

__attribute__((noinline, optnone))
static int64_t host_app_img_size_slot(int64_t w_ptr, int64_t h_ptr) {
  host_app_img_size((int64_t *)(uintptr_t)w_ptr, (int64_t *)(uintptr_t)h_ptr);
  return 0;
}

static int64_t host_app_img_render(void *dest, int64_t dest_w, int64_t dest_h,
                                   int64_t cx, int64_t cy, int64_t zoom100) {
  int dw, dh, z, sx, sy, ix, iy, o, s, half_w, half_h;
  uint8_t *out;
  if (!dest || dest_w <= 0 || dest_h <= 0 || emit_img_w <= 0 || emit_img_h <= 0 ||
      !emit_img_bgra)
    return -1;
  dw = (int)dest_w;
  dh = (int)dest_h;
  z = (int)zoom100;
  if (z < 1) z = 1;
  out = (uint8_t *)dest;
  half_w = dw / 2;
  half_h = dh / 2;
  for (sy = 0; sy < dh; sy++) {
    for (sx = 0; sx < dw; sx++) {
      ix = (int)cx + (sx - half_w) * 100 / z;
      iy = (int)cy + (sy - half_h) * 100 / z;
      o = (sy * dw + sx) * 4;
      if (ix < 0 || iy < 0 || ix >= emit_img_w || iy >= emit_img_h) {
        out[o] = 0;
        out[o + 1] = 0;
        out[o + 2] = 0;
        out[o + 3] = 255;
      } else {
        s = (iy * emit_img_w + ix) * 4;
        out[o] = emit_img_bgra[s];
        out[o + 1] = emit_img_bgra[s + 1];
        out[o + 2] = emit_img_bgra[s + 2];
        out[o + 3] = 255;
      }
    }
  }
  return 0;
}

/* Slot 20: bl _host_app_img_render — x0=dest x1=w x2=h x3=cx x4=cy x5=zoom100 */
__attribute__((noinline, optnone))
static int64_t host_app_img_render_slot(int64_t dest, int64_t dest_w) {
  int64_t dest_h, cx, cy, zoom100;
  __asm__ volatile("mov %0, x2\n\tmov %1, x3\n\tmov %2, x4\n\tmov %3, x5"
                   : "=r"(dest_h), "=r"(cx), "=r"(cy), "=r"(zoom100));
  return host_app_img_render((void *)(uintptr_t)dest, dest_w, dest_h, cx, cy,
                             zoom100);
}

/* --- File dialogs / slurp / spew (slots 21–25) --- */

static int64_t host_app_file_choose(int64_t a, int64_t b) {
  (void)a;
  (void)b;
  if (emit_headless) return -1;
  /* Drag-drop / --file: accept staged path once without a panel. */
  if (emit_file_open_once && emit_file_staged_set) {
    emit_file_open_once = 0;
    emit_file_log("emit-file: choose once path=%s", emit_file_staged);
    return 0;
  }
  __block int64_t ior = -1;
  emit_on_main_sync(^{
    emit_ensure_app();
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.title = @"Open File";
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    panel.allowsMultipleSelection = NO;
    NSModalResponse resp;
    if (emit_window) {
      __block NSModalResponse r = NSModalResponseCancel;
      dispatch_semaphore_t sem = dispatch_semaphore_create(0);
      [panel beginSheetModalForWindow:emit_window
                    completionHandler:^(NSModalResponse result) {
                      r = result;
                      dispatch_semaphore_signal(sem);
                    }];
      while (dispatch_semaphore_wait(sem, DISPATCH_TIME_NOW) != 0) {
        emit_pump_events(0.05);
      }
      resp = r;
    } else {
      resp = [panel runModal];
    }
    if (resp != NSModalResponseOK || !panel.URL) {
      ior = -1;
      return;
    }
    emit_file_stage_path(panel.URL.path.UTF8String);
    ior = 0;
  });
  emit_file_log("emit-file: choose ior=%lld path=%s",
                (long long)ior, emit_file_staged_set ? emit_file_staged : "(none)");
  return ior;
}

static int64_t host_app_file_save_as(int64_t a, int64_t b) {
  (void)a;
  (void)b;
  if (emit_headless) return -1;
  __block int64_t ior = -1;
  emit_on_main_sync(^{
    emit_ensure_app();
    NSSavePanel *panel = [NSSavePanel savePanel];
    panel.title = @"Save File";
    panel.canCreateDirectories = YES;
    if (emit_file_staged_set && emit_file_staged[0]) {
      NSString *path = @(emit_file_staged);
      panel.directoryURL = [NSURL fileURLWithPath:path.stringByDeletingLastPathComponent];
      panel.nameFieldStringValue = path.lastPathComponent;
    }
    NSModalResponse resp;
    if (emit_window) {
      __block NSModalResponse r = NSModalResponseCancel;
      dispatch_semaphore_t sem = dispatch_semaphore_create(0);
      [panel beginSheetModalForWindow:emit_window
                    completionHandler:^(NSModalResponse result) {
                      r = result;
                      dispatch_semaphore_signal(sem);
                    }];
      while (dispatch_semaphore_wait(sem, DISPATCH_TIME_NOW) != 0) {
        emit_pump_events(0.05);
      }
      resp = r;
    } else {
      resp = [panel runModal];
    }
    if (resp != NSModalResponseOK || !panel.URL) {
      ior = -1;
      return;
    }
    emit_file_stage_path(panel.URL.path.UTF8String);
    ior = 0;
  });
  return ior;
}

static int64_t host_app_file_path(int64_t dest, int64_t max) {
  if (!dest || max <= 0 || !emit_file_staged_set || !emit_file_staged[0])
    return 0;
  size_t n = strlen(emit_file_staged);
  if (n > (size_t)max) n = (size_t)max;
  memcpy((void *)(uintptr_t)dest, emit_file_staged, n);
  emit_file_log("emit-file: path dest=%p max=%lld -> %zu",
                (void *)(uintptr_t)dest, (long long)max, n);
  return (int64_t)n;
}

static int64_t host_app_file_slurp(void *dest, int64_t max, int64_t *out_u) {
  if (out_u) *out_u = 0;
  if (!dest || max <= 0) {
    emit_file_log("emit-file: slurp bad dest=%p max=%lld out_u=%p",
                  dest, (long long)max, (void *)out_u);
    return -2;
  }
  if (!emit_file_staged_set || !emit_file_staged[0]) {
    emit_file_log("emit-file: slurp no staged path out_u=%p", (void *)out_u);
    return -1;
  }
  FILE *f = fopen(emit_file_staged, "rb");
  if (!f) {
    emit_file_log("emit-file: slurp fopen fail %s", emit_file_staged);
    return -2;
  }
  if (fseek(f, 0, SEEK_END) != 0) {
    fclose(f);
    emit_file_log("emit-file: slurp fseek fail %s", emit_file_staged);
    return -2;
  }
  long sz = ftell(f);
  if (sz < 0) {
    fclose(f);
    emit_file_log("emit-file: slurp ftell fail %s", emit_file_staged);
    return -2;
  }
  rewind(f);
  size_t n = (size_t)sz;
  if (n > (size_t)max) n = (size_t)max;
  size_t got = fread(dest, 1, n, f);
  fclose(f);
  if (out_u) *out_u = (int64_t)got;
  {
    char head[64];
    size_t show = got < 48 ? got : 48;
    size_t i;
    for (i = 0; i < show; i++) {
      unsigned char c = ((unsigned char *)dest)[i];
      head[i] = (c >= 32 && c < 127) ? (char)c : '.';
    }
    head[show] = '\0';
    emit_file_log("emit-file: slurp dest=%p max=%lld out_u=%p *out_u=%lld got=%zu head=%s",
                  dest, (long long)max, (void *)out_u,
                  out_u ? (long long)*out_u : -1LL, got, head);
  }
  return 0;
}

/* Slot 24: bl _host_app_file_slurp — x0=dest x1=max x2=&u */
__attribute__((noinline, optnone))
static int64_t host_app_file_slurp_slot(int64_t dest, int64_t max) {
  int64_t *out_u;
  __asm__ volatile("mov %0, x2" : "=r"(out_u));
  emit_file_log("emit-file: slurp_slot dest=%lld max=%lld x2/out_u=%p",
                (long long)dest, (long long)max, (void *)out_u);
  return host_app_file_slurp((void *)(uintptr_t)dest, max, out_u);
}

static int64_t host_app_file_spew(int64_t src, int64_t nbytes) {
  if (!src || nbytes < 0) return -2;
  if (!emit_file_staged_set || !emit_file_staged[0]) return -1;
  FILE *f = fopen(emit_file_staged, "wb");
  if (!f) return -2;
  size_t n = (size_t)nbytes;
  size_t wrote = fwrite((const void *)(uintptr_t)src, 1, n, f);
  int rc = fclose(f);
  if (wrote != n || rc != 0) return -2;
  return 0;
}

/* Slot 26: (APP-SIZE?) bl _host_app_size — x0=&cols x1=&rows; ret -1 if dirty. */
static int64_t host_app_size(int64_t *cols, int64_t *rows) {
  if (cols) *cols = emit_pending_cols;
  if (rows) *rows = emit_pending_rows;
  if (emit_size_dirty) {
    emit_size_dirty = 0;
    return -1;
  }
  return 0;
}

static int64_t host_app_size_slot(int64_t cols_ptr, int64_t rows_ptr) {
  return host_app_size((int64_t *)(uintptr_t)cols_ptr,
                       (int64_t *)(uintptr_t)rows_ptr);
}

/* Slot 27: TIME&DATE blr veneer — x0 = int64_t out[6]
 * (sec, min, hour, day, month 1..12, year). Matches KernelBridge. */
static int64_t host_time_date(int64_t out_ptr, int64_t unused) {
  (void)unused;
  int64_t *out = (int64_t *)(uintptr_t)out_ptr;
  if (!out) return 0;
  time_t now = time(NULL);
  struct tm tm;
  if (!localtime_r(&now, &tm)) {
    out[0] = 0; out[1] = 0; out[2] = 0;
    out[3] = 1; out[4] = 1; out[5] = 1970;
    return 0;
  }
  out[0] = tm.tm_sec;
  out[1] = tm.tm_min;
  out[2] = tm.tm_hour;
  out[3] = tm.tm_mday;
  out[4] = tm.tm_mon + 1;
  out[5] = tm.tm_year + 1900;
  if (getenv("EMIT_DEBUG")) {
    fprintf(stderr, "host_time_date: %lld-%02lld-%02lld %02lld:%02lld:%02lld\n",
            (long long)out[5], (long long)out[4], (long long)out[3],
            (long long)out[2], (long long)out[1], (long long)out[0]);
  }
  return 0;
}

/* Slot 28: CLIP! bl _host_clip_set — x0=ptr x1=len. */
static int64_t host_clip_set(int64_t ptr, int64_t len) {
  if (!ptr || len < 0) return 0;
  @autoreleasepool {
    NSData *data = [NSData dataWithBytes:(const void *)(uintptr_t)ptr
                                  length:(NSUInteger)len];
    NSString *s = [[NSString alloc] initWithData:data
                                        encoding:NSUTF8StringEncoding];
    if (!s) s = [[NSString alloc] initWithData:data
                                      encoding:NSISOLatin1StringEncoding];
    if (!s) return 0;
    NSPasteboard *pb = [NSPasteboard generalPasteboard];
    [pb clearContents];
    [pb setString:s forType:NSPasteboardTypeString];
  }
  return 0;
}

/* Slot 29: CLIP@ bl _host_clip_get — x0=dest x1=max; ret length. */
static int64_t host_clip_get(int64_t ptr, int64_t max) {
  if (!ptr || max <= 0) return 0;
  @autoreleasepool {
    NSString *s = [[NSPasteboard generalPasteboard]
                   stringForType:NSPasteboardTypeString];
    if (!s) return 0;
    NSData *data = [s dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) return 0;
    NSUInteger n = data.length;
    if (n > (NSUInteger)max) n = (NSUInteger)max;
    memcpy((void *)(uintptr_t)ptr, data.bytes, n);
    return (int64_t)n;
  }
}

/* Slot 30: CWD@ bl _host_cwd_get — x0=dest x1=max; ret length. */
static int64_t host_cwd_get(int64_t ptr, int64_t max) {
  char tmp[PATH_MAX];
  if (!ptr || max <= 0) return 0;
  if (!getcwd(tmp, sizeof tmp)) return 0;
  size_t n = strlen(tmp);
  if (n > (size_t)max) n = (size_t)max;
  memcpy((void *)(uintptr_t)ptr, tmp, n);
  return (int64_t)n;
}

/* Slot 31: SYSTEM blr veneer — x0=cmd x1=len; ret exit status or -1.
 * Matches KernelBridge system_hook (NUL-terminate, system(3)). */
static int64_t host_system(int64_t cmd_ptr, int64_t len) {
  if (!cmd_ptr || len <= 0 || len > 65535) return -1;
  char *buf = (char *)malloc((size_t)len + 1);
  if (!buf) return -1;
  memcpy(buf, (const void *)(uintptr_t)cmd_ptr, (size_t)len);
  buf[len] = '\0';
  int st = system(buf);
  free(buf);
  if (st < 0) return -1;
  if (WIFEXITED(st)) return (int64_t)WEXITSTATUS(st);
  return -1;
}

/* Slots 34–37: CORES. The sliced kernel has no _kernel_task_run.
 * ACTIVATE blrs slot 34 with the task in x0. STOP/PAUSE on a worker
 * tail-branch to slot 35, which longjmps back to emit_task_run.
 * Slot 36 is "is this thread a worker?". Slot 37 is CORES-JOIN. */
#define CORE_N 10
#define CORE_BACK 64

static pthread_mutex_t core_mu = PTHREAD_MUTEX_INITIALIZER;
static dispatch_queue_t core_q[CORE_N];
static int core_depth[CORE_N];
static int core_ready;
static int core_inflight;
static int core_join_waiters;
static dispatch_semaphore_t core_join_sem;
static uint64_t core_back[CORE_BACK];
static int core_back_n;

static _Thread_local sigjmp_buf emit_core_jmp;
static _Thread_local int emit_on_core;
static _Thread_local int emit_core_status;

void emit_core_longjmp(int64_t status) {
  emit_core_status = (int)status;
  siglongjmp(emit_core_jmp, 1);
}

/* x0 = 0 on STOP, 1 on PAUSE. x27 is the task. VM regs are still live. */
__attribute__((naked))
static void host_core_leave(void) {
  __asm__(
    "str x19, [x27, #16]\n"
    "str x20, [x27, #24]\n"
    "str x22, [x27, #32]\n"
    "str x23, [x27, #40]\n"
    "b _emit_core_longjmp\n"
  );
}

static int emit_task_run(uint64_t task) {
  uint64_t ip, tos, dsp, rsp;
  if (sigsetjmp(emit_core_jmp, 1) != 0) {
    emit_on_core = 0;
    return emit_core_status;
  }
  emit_on_core = 1;
  memcpy(&ip,  (void *)(uintptr_t)(task + 16), 8);
  memcpy(&tos, (void *)(uintptr_t)(task + 24), 8);
  memcpy(&dsp, (void *)(uintptr_t)(task + 32), 8);
  memcpy(&rsp, (void *)(uintptr_t)(task + 40), 8);
  __asm__ volatile(
    "mov x27, %0\n\t"
    "mov x19, %1\n\t"
    "mov x20, %2\n\t"
    "mov x22, %3\n\t"
    "mov x23, %4\n\t"
    "movz x28, #0\n\t"
    "ldr x21, [x19], #8\n\t"
    "ldr x1, [x21]\n\t"
    "br x1\n\t"
    :
    : "r"(task), "r"(ip), "r"(tos), "r"(dsp), "r"(rsp)
    : "x0", "x1", "x2", "x3", "x16", "x17",
      "x19", "x20", "x21", "x22", "x23", "x27", "x28", "x30", "memory"
  );
  return -1;
}

typedef struct {
  uint64_t task;
  int idx;
} CoreJob;

static void core_finish(uint64_t task, int idx);

static void core_run(void *p) {
  CoreJob *job = (CoreJob *)p;
  uint64_t task = job->task;
  int idx = job->idx;
  free(job);
  int rc = emit_task_run(task);
  if (getenv("EMIT_DEBUG"))
    fprintf(stderr, "core rc %d task %llx slot %d\n",
            rc, (unsigned long long)task, idx);
  if (rc == 1) {
    CoreJob *again = (CoreJob *)malloc(sizeof *again);
    if (!again) die("core job");
    again->task = task;
    again->idx = idx;
    dispatch_async_f(core_q[idx], again, core_run);
    return;
  }
  core_finish(task, idx);
}

static void core_ensure(void) {
  if (core_ready) return;
  core_join_sem = dispatch_semaphore_create(0);
  for (int i = 0; i < CORE_N; i++) {
    char name[32];
    snprintf(name, sizeof name, "64Forth.core.%d", i);
    core_q[i] = dispatch_queue_create(name, DISPATCH_QUEUE_SERIAL);
    core_depth[i] = 0;
  }
  core_ready = 1;
}

static void core_launch(uint64_t task, int idx) {
  CoreJob *job = (CoreJob *)malloc(sizeof *job);
  if (!job) die("core job");
  job->task = task;
  job->idx = idx;
  if (getenv("EMIT_DEBUG"))
    fprintf(stderr, "core schedule %llx slot %d\n",
            (unsigned long long)task, idx);
  dispatch_async_f(core_q[idx], job, core_run);
}

static void core_finish(uint64_t task, int idx) {
  (void)task;
  pthread_mutex_lock(&core_mu);
  if (core_depth[idx] > 0) core_depth[idx]--;
  if (core_inflight > 0) core_inflight--;
  uint64_t next = 0;
  if (core_depth[idx] == 0 && core_back_n > 0) {
    next = core_back[0];
    memmove(core_back, core_back + 1, (size_t)(core_back_n - 1) * sizeof next);
    core_back_n--;
    core_depth[idx]++;
  }
  int signal = 0;
  if (core_inflight == 0 && core_join_waiters > 0) {
    core_join_waiters--;
    signal = 1;
  }
  pthread_mutex_unlock(&core_mu);
  if (next) core_launch(next, idx);
  if (signal) dispatch_semaphore_signal(core_join_sem);
}

static int64_t host_core_schedule(int64_t task, int64_t unused) {
  (void)unused;
  pthread_mutex_lock(&core_mu);
  core_ensure();
  core_inflight++;
  int idx = -1;
  for (int i = 0; i < CORE_N; i++) {
    if (core_depth[i] == 0) { idx = i; break; }
  }
  if (idx >= 0) {
    core_depth[idx]++;
    pthread_mutex_unlock(&core_mu);
    core_launch((uint64_t)task, idx);
    return 0;
  }
  if (core_back_n < CORE_BACK)
    core_back[core_back_n++] = (uint64_t)task;
  pthread_mutex_unlock(&core_mu);
  return 0;
}

static int64_t host_core_is_worker(int64_t a, int64_t b) {
  (void)a; (void)b;
  return emit_on_core ? 1 : 0;
}

static int64_t host_core_join(int64_t a, int64_t b) {
  (void)a; (void)b;
  pthread_mutex_lock(&core_mu);
  core_ensure();
  if (core_inflight == 0) {
    pthread_mutex_unlock(&core_mu);
    return 0;
  }
  core_join_waiters++;
  pthread_mutex_unlock(&core_mu);
  dispatch_semaphore_wait(core_join_sem, DISPATCH_TIME_FOREVER);
  return 0;
}

/* Slot 32: MS bl _nanosleep — x0=req timespec* x1=rem timespec*. */
static int64_t host_ms_nanosleep(int64_t req, int64_t rem) {
  return (int64_t)nanosleep((const struct timespec *)(uintptr_t)req,
                            (struct timespec *)(uintptr_t)rem);
}

/* Slot table — must match Emitter reloc.fth HOST-APP slots 0–37. */
static emit_host_fn host_fn[EMIT_HOST_SLOTS] = {
  host_app_open,
  host_app_close,
  host_app_blit,
  host_app_pblit,
  host_app_keyq,
  host_app_key,
  host_app_name,
  host_app_tone,
  host_app_pump,
  host_ms_gettimeofday,
  host_malloc,
  host_free,
  host_bi_mul_slot,
  host_bi_divmod_slot,
  host_bi_isqrt_slot,
  host_app_mouse_slot,
  host_app_cblit_slot,
  host_app_img_choose,
  host_app_img_load,
  host_app_img_size_slot,
  host_app_img_render_slot,
  host_app_file_choose,
  host_app_file_save_as,
  host_app_file_path,
  host_app_file_slurp_slot,
  host_app_file_spew,
  host_app_size_slot,
  host_time_date,
  host_clip_set,
  host_clip_get,
  host_cwd_get,
  host_system,
  host_ms_nanosleep,
  host_realloc,
  host_core_schedule,
  (emit_host_fn)(void *)host_core_leave,
  host_core_is_worker,
  host_core_join
};
