// Nạp vào Godot khi chạy thử (DYLD_INSERT_LIBRARIES) để cửa sổ thử không giành màn hình của người đang dùng máy:
// - app chạy dạng Accessory (không icon Dock, không tự kích hoạt)
// - mọi lệnh kích hoạt app thành no-op
// - cửa sổ đặt xuống dưới cùng thay vì lên trước / làm cửa sổ chính
// Build: tools/nofocus/build.sh   Dùng: tools/run.sh tự nạp khi có file libnofocus.dylib (GM_FOCUS=1 để tắt).
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>

static IMP orig_setPolicy;
static BOOL nf_setPolicy(id self, SEL _cmd, NSApplicationActivationPolicy p) {
	return ((BOOL (*)(id, SEL, NSApplicationActivationPolicy))orig_setPolicy)(self, _cmd, NSApplicationActivationPolicyAccessory);
}
static void nf_noop_bool(id self, SEL _cmd, BOOL flag) {}
static void nf_noop(id self, SEL _cmd) {}
static BOOL nf_ra_activate(id self, SEL _cmd, NSApplicationActivationOptions o) { return NO; }
static void nf_orderBack(id self, SEL _cmd, id sender) { [(NSWindow *)self orderBack:nil]; }
static void nf_orderBackNoArg(id self, SEL _cmd) { [(NSWindow *)self orderBack:nil]; }
static void nf_noop_id(id self, SEL _cmd, id x) {}
static BOOL nf_no(id self, SEL _cmd) { return NO; }

static void swap(Class c, SEL s, IMP imp, IMP *orig) {
	Method m = class_getInstanceMethod(c, s);
	if (!m) return;
	IMP o = method_setImplementation(m, imp);
	if (orig) *orig = o;
}

__attribute__((constructor)) static void nofocus_init(void) {
	Class app = [NSApplication class];
	swap(app, @selector(setActivationPolicy:), (IMP)nf_setPolicy, &orig_setPolicy);
	swap(app, @selector(activateIgnoringOtherApps:), (IMP)nf_noop_bool, NULL);
	swap(app, @selector(activate), (IMP)nf_noop, NULL);
	swap(app, @selector(unhide:), (IMP)nf_noop_id, NULL);
	swap([NSRunningApplication class], @selector(activateWithOptions:), (IMP)nf_ra_activate, NULL);
	Class win = [NSWindow class];
	swap(win, @selector(makeKeyAndOrderFront:), (IMP)nf_orderBack, NULL);
	swap(win, @selector(orderFront:), (IMP)nf_orderBack, NULL);
	swap(win, @selector(orderFrontRegardless), (IMP)nf_orderBackNoArg, NULL);
	swap(win, @selector(makeKeyWindow), (IMP)nf_noop, NULL);
	swap(win, @selector(makeMainWindow), (IMP)nf_noop, NULL);
	swap(win, @selector(toggleFullScreen:), (IMP)nf_noop_id, NULL);
	swap(win, @selector(canBecomeKeyWindow), (IMP)nf_no, NULL);
	swap(win, @selector(canBecomeMainWindow), (IMP)nf_no, NULL);
}
