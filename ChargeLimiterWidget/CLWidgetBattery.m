#import "CLWidgetBattery.h"

#import <IOKit/IOKitLib.h>

static NSDictionary<NSString *, NSNumber *> * CLWidgetBatteryProperties(void) {
    const char *serviceNames[] = { "AppleSmartBattery", "IOPMPowerSource" };
    for (size_t i = 0; i < sizeof(serviceNames) / sizeof(serviceNames[0]); i++) {
        io_service_t service = IOServiceGetMatchingService(
            kIOMasterPortDefault,
            IOServiceMatching(serviceNames[i])
        );
        if (service == IO_OBJECT_NULL) {
            continue;
        }

        CFMutableDictionaryRef properties = NULL;
        kern_return_t result = IORegistryEntryCreateCFProperties(
            service,
            &properties,
            kCFAllocatorDefault,
            0
        );
        IOObjectRelease(service);

        if (result != KERN_SUCCESS || properties == NULL) {
            continue;
        }

        NSDictionary *raw = (__bridge_transfer NSDictionary *)properties;
        NSMutableDictionary<NSString *, NSNumber *> *parsed = [NSMutableDictionary dictionary];
        NSArray<NSString *> *keys = @[
            @"CurrentCapacity",
            @"IsCharging",
            @"ExternalConnected",
            @"ExternalChargeCapable"
        ];
        for (NSString *key in keys) {
            id value = raw[key];
            if ([value isKindOfClass:[NSNumber class]]) {
                parsed[key] = value;
            }
        }
        if (parsed.count > 0) {
            return parsed;
        }
    }
    return nil;
}

NSDictionary<NSString *, NSNumber *> * CLWidgetReadBatteryInfo(void) {
    @autoreleasepool {
        return CLWidgetBatteryProperties();
    }
}
