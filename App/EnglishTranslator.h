#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface EnglishTranslator : NSObject
- (nullable instancetype)initWithDirectory:(NSString *)directory error:(NSError **)error;
- (BOOL)fitsKeyboardInput:(NSString *)text;
- (nullable NSString *)translate:(NSString *)text cancelled:(BOOL (^)(void))cancelled error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
