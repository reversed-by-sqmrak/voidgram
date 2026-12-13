#import "PSKeyValueDecoder.h"

#import <objc/runtime.h>

@interface PSKeyValueDecoder ()
{
    NSData *_data;
 
@public
    uint8_t const *_currentPtr;
    uint8_t const *_begin;
    uint8_t const *_end;
    
    PSKeyValueDecoder *_tempCoder;
}

@end

// Bounds checking, added after a hard reset left a client that launched, drew
// its chat list and then never opened a conversation again.
//
// The blobs this decoder reads — TGConversation, drafts, per-peer input state —
// come out of sqlite, and a database damaged by a power cut hands back garbage
// that still looks like a blob. Every length and count below used to be taken
// from that data and used unchecked: `count` drove a loop up to 2^32, `strlen`
// ran off the end of the buffer looking for a class name, and each read
// advanced a raw pointer with nothing to stop it. This runs on the database
// queue, which the main thread waits on synchronously to open a chat, so the
// result is not a crash but a client that is simply dead.
//
// Every reader now takes the end of the buffer it may touch. On any
// inconsistency the cursor is parked at that end, which unwinds the whole parse
// — outer loops see no room left and stop — and the caller gets nil or zero.
// A blob we cannot trust yields nothing, which the callers already handle,
// because that is what an absent value looks like to them.

static inline bool hasRoom(uint8_t const *currentPtr, uint8_t const *end, NSUInteger needed)
{
    return end >= currentPtr && (NSUInteger)(end - currentPtr) >= needed;
}

static  uint32_t readLength(uint8_t const **currentPtr, uint8_t const *end)
{
    uint32_t result = 0;

    for (int i = 0; i < 5; i++)
    {
        if (!hasRoom(*currentPtr, end, 1))
        {
            *currentPtr = end;
            return 0;
        }

        uint8_t byte = *(*currentPtr);
        result |= (uint32_t)(byte & 127) << (7 * i);

        if (!(byte & 128))
            break;

        (*currentPtr)++;
    }

    (*currentPtr)++;

    return result;
}

static  NSString *readString(uint8_t const **currentPtr, uint8_t const *end)
{
    uint32_t stringLength = readLength(currentPtr, end);
    if (!hasRoom(*currentPtr, end, stringLength))
    {
        *currentPtr = end;
        return nil;
    }

    NSString *string = [[NSString alloc] initWithBytes:*currentPtr length:stringLength encoding:NSUTF8StringEncoding];
    (*currentPtr) += stringLength;
    return string;
}

static  void skipString(uint8_t const **currentPtr, uint8_t const *end)
{
    uint32_t stringLength = readLength(currentPtr, end);
    if (!hasRoom(*currentPtr, end, stringLength))
        *currentPtr = end;
    else
        (*currentPtr) += stringLength;
}

static  int32_t readInt32(uint8_t const **currentPtr, uint8_t const *end)
{
    if (!hasRoom(*currentPtr, end, 4))
    {
        *currentPtr = end;
        return 0;
    }

    int32_t number;
    memcpy(&number, *currentPtr, 4);
    (*currentPtr) += 4;
    return number;
}

static  void skipInt32(uint8_t const **currentPtr, uint8_t const *end)
{
    if (!hasRoom(*currentPtr, end, 4))
        *currentPtr = end;
    else
        (*currentPtr) += 4;
}

static  int64_t readInt64(uint8_t const **currentPtr, uint8_t const *end)
{
    if (!hasRoom(*currentPtr, end, 8))
    {
        *currentPtr = end;
        return 0;
    }

    int64_t number;
    memcpy(&number, *currentPtr, 8);

    (*currentPtr) += 8;
    return number;
}

static double readDouble(uint8_t const **currentPtr, uint8_t const *end)
{
    if (!hasRoom(*currentPtr, end, 8))
    {
        *currentPtr = end;
        return 0.0;
    }

    double number;
    memcpy(&number, *currentPtr, 8);

    (*currentPtr) += 8;
    return number;
}

static void skipInt64(uint8_t const **currentPtr, uint8_t const *end)
{
    if (!hasRoom(*currentPtr, end, 8))
        *currentPtr = end;
    else
        (*currentPtr) += 8;
}

// Reads the 4-byte length that prefixes an object, array or dictionary and
// returns where that value ends, clamped to the buffer. Returns false when there
// is not even room for the header.
static bool readContainerHeader(uint8_t const **currentPtr, uint8_t const *end, uint8_t const **objectEnd)
{
    if (!hasRoom(*currentPtr, end, 4))
    {
        *currentPtr = end;
        *objectEnd = end;
        return false;
    }

    uint32_t objectLength;
    memcpy(&objectLength, *currentPtr, 4);
    (*currentPtr) += 4;

    *objectEnd = hasRoom(*currentPtr, end, objectLength) ? (*currentPtr) + objectLength : end;
    return true;
}

static id<PSCoding> readObject(uint8_t const **currentPtr, uint8_t const *end, PSKeyValueDecoder *tempCoder)
{
    uint8_t const *objectEnd = NULL;
    if (!readContainerHeader(currentPtr, end, &objectEnd))
        return nil;

    // The class name is NUL-terminated inside the object. strlen would happily
    // walk past the end of the buffer looking for that NUL; memchr will not.
    const char *className = (const char *)(*currentPtr);
    uint8_t const *terminator = (uint8_t const *)memchr(className, 0, (size_t)(objectEnd - *currentPtr));
    if (terminator == NULL)
    {
        *currentPtr = objectEnd;
        return nil;
    }

    (*currentPtr) += (terminator - (uint8_t const *)className) + 1;

    id<PSCoding> object = nil;

    Class<PSCoding> objectClass = objc_getClass(className);
    if (objectClass != nil)
    {
        tempCoder->_begin = *currentPtr;
        tempCoder->_end = objectEnd;
        tempCoder->_currentPtr = tempCoder->_begin;

        object = [(id<PSCoding>)[(id)objectClass alloc] initWithKeyValueCoder:tempCoder];
    }

   *currentPtr = objectEnd;

    return object;
}

static  void skipObject(uint8_t const **currentPtr, uint8_t const *end)
{
    uint8_t const *objectEnd = NULL;
    readContainerHeader(currentPtr, end, &objectEnd);
    *currentPtr = objectEnd;
}

static  NSArray *readArray(uint8_t const **currentPtr, uint8_t const *end, PSKeyValueDecoder *tempCoder)
{
    uint8_t const *objectEnd = NULL;
    if (!readContainerHeader(currentPtr, end, &objectEnd))
        return nil;

    uint32_t count = readLength(currentPtr, objectEnd);

    // Every element carries at least a four-byte header, so a count that cannot
    // fit in what is left is not a count. Without this a damaged blob asks for
    // billions of iterations on the database queue.
    if (!hasRoom(*currentPtr, objectEnd, (NSUInteger)count * 4))
    {
        *currentPtr = objectEnd;
        return nil;
    }

    NSMutableArray *array = [[NSMutableArray alloc] initWithCapacity:count];

    for (uint32_t i = 0; i < count; i++)
    {
        if (*currentPtr >= objectEnd)
            break;

        id<PSCoding> object = readObject(currentPtr, objectEnd, tempCoder);
        if (object != nil)
            [array addObject:object];
    }

   *currentPtr = objectEnd;

    return array;
}

static void skipArray(uint8_t const **currentPtr, uint8_t const *end)
{
    uint8_t const *objectEnd = NULL;
    readContainerHeader(currentPtr, end, &objectEnd);
    *currentPtr = objectEnd;
}

static NSDictionary *readInt32Dictionary(uint8_t const **currentPtr, uint8_t const *end, PSKeyValueDecoder *tempCoder)
{
    uint8_t const *objectEnd = NULL;
    if (!readContainerHeader(currentPtr, end, &objectEnd))
        return nil;

    uint32_t count = readLength(currentPtr, objectEnd);

    // Four bytes of key plus at least four of value per entry.
    if (!hasRoom(*currentPtr, objectEnd, (NSUInteger)count * 8))
    {
        *currentPtr = objectEnd;
        return nil;
    }

    NSMutableDictionary *dict = [[NSMutableDictionary alloc] initWithCapacity:count];

    for (uint32_t i = 0; i < count; i++)
    {
        if (*currentPtr >= objectEnd)
            break;

        int32_t key = readInt32(currentPtr, objectEnd);

        id<PSCoding> object = readObject(currentPtr, objectEnd, tempCoder);
        if (object != nil) {
            dict[@(key)] = object;
        }
    }

   *currentPtr = objectEnd;

    return dict;
}

static void skipInt32Dictionary(uint8_t const **currentPtr, uint8_t const *end)
{
    uint8_t const *objectEnd = NULL;
    readContainerHeader(currentPtr, end, &objectEnd);
    *currentPtr = objectEnd;
}

static NSData *readData(uint8_t const **currentPtr, uint8_t const *end)
{
    uint32_t length = readLength(currentPtr, end);
    if (!hasRoom(*currentPtr, end, length))
    {
        *currentPtr = end;
        return nil;
    }

    NSData *data = [[NSData alloc] initWithBytes:*currentPtr length:length];

   *currentPtr += length;

    return data;
}

static void readBytes(uint8_t const **currentPtr, uint8_t const *end, uint8_t *value, NSUInteger maxLength)
{
    uint32_t length = readLength(currentPtr, end);
    if (!hasRoom(*currentPtr, end, length))
    {
        *currentPtr = end;
        return;
    }

    memcpy(value, *currentPtr, MIN((uint32_t)maxLength, length));

   *currentPtr += length;
}

static void skipData(uint8_t const **currentPtr, uint8_t const *end)
{
    uint32_t length = readLength(currentPtr, end);
    if (!hasRoom(*currentPtr, end, length))
        *currentPtr = end;
    else
        (*currentPtr) += length;
}

static  void skipField(uint8_t const **currentPtr, uint8_t const *end)
{
    if (!hasRoom(*currentPtr, end, 1))
    {
        *currentPtr = end;
        return;
    }

    uint8_t fieldType = *(*currentPtr);
    (*currentPtr)++;

    switch (fieldType)
    {
        case PSKeyValueCoderFieldTypeString:
        {
            skipString(currentPtr, end);
            break;
        }
        case PSKeyValueCoderFieldTypeInt32:
        {
            skipInt32(currentPtr, end);
            break;
        }
        case PSKeyValueCoderFieldTypeInt64:
        {
            skipInt64(currentPtr, end);
            break;
        }
        case PSKeyValueCoderFieldTypeCustomClass:
        {
            skipObject(currentPtr, end);
            break;
        }
        case PSKeyValueCoderFieldTypeArray:
        {
            skipArray(currentPtr, end);
            break;
        }
        case PSKeyValueCoderFieldTypeData:
        {
            skipData(currentPtr, end);
            break;
        }
        case PSKeyValueCoderFieldTypeInt32Dictionary:
        {
            skipInt32Dictionary(currentPtr, end);
            break;
        }
        case PSKeyValueCoderFieldTypeDouble:
        {
            skipInt64(currentPtr, end);
            break;
        }
        default:
            // An unknown tag means the stream is no longer aligned to anything.
            // Guessing a size here is how a parse walks off into the rest of the
            // buffer; stop instead.
            *currentPtr = end;
            break;
    }
}

@implementation PSKeyValueDecoder

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        
    }
    return self;
}

- (instancetype)initWithData:(NSData *)data
{
    self = [super init];
    if (self != nil)
    {
        _data = data;
        
        _begin = (uint8_t const *)[_data bytes];
        _end = _begin + [_data length];
        _currentPtr = _begin;
    }
    return self;
}

- (void)resetData:(NSData *)data
{
    _data = data;
    
    _begin = (uint8_t const *)[_data bytes];
    _end = _begin + [_data length];
    _currentPtr = _begin;
}

- (void)resetBytes:(uint8_t const *)bytes length:(NSUInteger)length
{
    _data = nil;
    
    _begin = bytes;
    _end = _begin + length;
    _currentPtr = _begin;
}

- (void)rewind {
    _begin = (uint8_t const *)[_data bytes];
    _end = _begin + [_data length];
    _currentPtr = _begin;
}

static bool skipToValueForRawKey(PSKeyValueDecoder *self, uint8_t const *key, NSUInteger keyLength)
{
    uint8_t const *middlePtr = self->_currentPtr;
    
    for (int i = 0; i < 2; i++)
    {
        uint8_t const *scanEnd = self->_end;
        
        if (i == 1)
        {
            self->_currentPtr = self->_begin;
            scanEnd = middlePtr;
        }
        
        while (self->_currentPtr < scanEnd)
        {
            uint8_t const *keyStart = self->_currentPtr;
            uint32_t compareKeyLength = readLength(&self->_currentPtr, self->_end);

            // The stored key has to fit in the buffer before it can be compared
            // with; memcmp of keyLength bytes against a truncated blob reads past
            // the end. The old code only rejected absurd lengths after the
            // comparison had already happened.
            if (!hasRoom(self->_currentPtr, self->_end, compareKeyLength) || compareKeyLength > 1000)
                return false;

            if (compareKeyLength != keyLength || memcmp(key, self->_currentPtr, keyLength))
            {
                self->_currentPtr += compareKeyLength;
                skipField(&self->_currentPtr, self->_end);

                // A field that consumed nothing means the stream stopped making
                // sense; without this the loop sits on the same byte forever.
                if (self->_currentPtr <= keyStart)
                    return false;

                continue;
            }

            self->_currentPtr += compareKeyLength;

            // Every caller reads a field-type byte the moment this returns true.
            if (!hasRoom(self->_currentPtr, self->_end, 1))
                return false;

            return true;
        }
    }
    
    return false;
}

static NSString *decodeStringForRawKey(PSKeyValueDecoder *self, uint8_t const *key, NSUInteger keyLength)
{
    if (skipToValueForRawKey(self, key, keyLength))
    {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeString)
            return readString(&self->_currentPtr, self->_end);
        else if (fieldType == PSKeyValueCoderFieldTypeInt32)
            return [[NSString alloc] initWithFormat:@"%" PRId32 "", readInt32(&self->_currentPtr, self->_end)];
        else if (fieldType == PSKeyValueCoderFieldTypeInt64)
            return [[NSString alloc] initWithFormat:@"%" PRId64 "", readInt64(&self->_currentPtr, self->_end)];
        else
        {
            skipField(&self->_currentPtr, self->_end);
            
            return nil;
        }
    }
    
    return nil;
}

- (NSString *)decodeStringForKey:(NSString *)key
{
    NSData *keyData = [key dataUsingEncoding:NSUTF8StringEncoding];
    return decodeStringForRawKey(self, (uint8_t const *)[keyData bytes], [keyData length]);
}

- (NSString *)decodeStringForCKey:(const char *)key
{
    return decodeStringForRawKey(self, (uint8_t const *)key, (NSUInteger)strlen(key));
}

static int32_t decodeInt32ForRawKey(PSKeyValueDecoder *self, uint8_t const *key, NSUInteger keyLength)
{
    if (skipToValueForRawKey(self, key, keyLength))
    {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeString)
            return (int32_t)[readString(&self->_currentPtr, self->_end) intValue];
        else if (fieldType == PSKeyValueCoderFieldTypeInt32)
            return readInt32(&self->_currentPtr, self->_end);
        else if (fieldType == PSKeyValueCoderFieldTypeInt64)
            return (int32_t)readInt64(&self->_currentPtr, self->_end);
        else
        {
            skipField(&self->_currentPtr, self->_end);
            
            return 0;
        }
    }
    
    return 0;
}

- (int32_t)decodeInt32ForKey:(NSString *)key
{
    NSData *keyData = [key dataUsingEncoding:NSUTF8StringEncoding];
    return decodeInt32ForRawKey(self, (uint8_t const *)[keyData bytes], [keyData length]);
}

- (int32_t)decodeInt32ForCKey:(const char *)key
{
    return decodeInt32ForRawKey(self, (uint8_t const *)key, strlen(key));
}

static int64_t decodeInt64ForRawKey(PSKeyValueDecoder *self, uint8_t const *key, NSUInteger keyLength)
{
    if (skipToValueForRawKey(self, key, keyLength))
    {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeString)
            return (int64_t)[readString(&self->_currentPtr, self->_end) longLongValue];
        else if (fieldType == PSKeyValueCoderFieldTypeInt32)
            return readInt32(&self->_currentPtr, self->_end);
        else if (fieldType == PSKeyValueCoderFieldTypeInt64)
            return readInt64(&self->_currentPtr, self->_end);
        else
        {
            skipField(&self->_currentPtr, self->_end);
            return 0;
        }
    }
    
    return 0;
}

- (int64_t)decodeInt64ForKey:(NSString *)key
{
    NSData *keyData = [key dataUsingEncoding:NSUTF8StringEncoding];
    return decodeInt64ForRawKey(self, (uint8_t const *)[keyData bytes], [keyData length]);
}

- (int64_t)decodeInt64ForCKey:(const char *)key
{
    return decodeInt64ForRawKey(self, (uint8_t const *)key, strlen(key));
}

static id<PSCoding> decodeObjectForRawKey(PSKeyValueDecoder *self, uint8_t const *key, NSUInteger keyLength)
{
    if (skipToValueForRawKey(self, key, keyLength))
    {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeCustomClass)
        {
            if (self->_tempCoder == nil)
                self->_tempCoder = [[PSKeyValueDecoder alloc] init];
            return readObject(&self->_currentPtr, self->_end, self->_tempCoder);
        }
        else
        {
            skipField(&self->_currentPtr, self->_end);
            
            return nil;
        }
    }
    
    return nil;
}

- (id<PSCoding>)decodeObjectForKey:(NSString *)key
{
    NSData *keyData = [key dataUsingEncoding:NSUTF8StringEncoding];
    return decodeObjectForRawKey(self, (uint8_t const *)[keyData bytes], [keyData length]);
}

- (id<PSCoding>)decodeObjectForCKey:(const char *)key
{
    return decodeObjectForRawKey(self, (uint8_t const *)key, strlen(key));
}

static NSArray *decodeArrayForRawKey(PSKeyValueDecoder *self, uint8_t const *key, NSUInteger keyLength)
{
    if (skipToValueForRawKey(self, key, keyLength))
    {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeArray)
        {
            if (self->_tempCoder == nil)
                self->_tempCoder = [[PSKeyValueDecoder alloc] init];
            return readArray(&self->_currentPtr, self->_end, self->_tempCoder);
        }
        else
        {
            skipField(&self->_currentPtr, self->_end);
            
            return nil;
        }
    }
    
    return nil;
}

- (NSArray *)decodeArrayForKey:(NSString *)key
{
    NSData *keyData = [key dataUsingEncoding:NSUTF8StringEncoding];
    return decodeArrayForRawKey(self, (uint8_t const *)[keyData bytes], [keyData length]);
}

- (NSArray *)decodeArrayForCKey:(const char *)key
{
    return decodeArrayForRawKey(self, (uint8_t const *)key, strlen(key));
}

static NSData *decodeDataForRawKey(PSKeyValueDecoder *self, uint8_t const *key, NSUInteger keyLength)
{
    if (skipToValueForRawKey(self, key, keyLength))
    {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeData)
        {
            return readData(&self->_currentPtr, self->_end);
        }
        else
        {
            skipField(&self->_currentPtr, self->_end);
            
            return nil;
        }
    }
    
    return nil;
}

static void decodeBytesForRawKey(PSKeyValueDecoder *self, uint8_t const *key, NSUInteger keyLength, uint8_t *value, NSUInteger maxLength)
{
    if (skipToValueForRawKey(self, key, keyLength))
    {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeData)
        {
            readBytes(&self->_currentPtr, self->_end, value, maxLength);
        }
        else
        {
            skipField(&self->_currentPtr, self->_end);
        }
    }
}

- (NSData *)decodeDataCorCKey:(const char *)key
{
    return decodeDataForRawKey(self, (uint8_t const *)key, strlen(key));
}

- (void)decodeBytesForCKey:(const char *)key value:(uint8_t *)value length:(NSUInteger)length
{
    decodeBytesForRawKey(self, (uint8_t const *)key, strlen(key), value, length);
}

- (NSDictionary *)decodeObjectsByKeys
{
    NSMutableDictionary *dict = [[NSMutableDictionary alloc] init];
    
    if (self->_tempCoder == nil)
        self->_tempCoder = [[PSKeyValueDecoder alloc] init];
    
    self->_currentPtr = self->_begin;
    while (self->_currentPtr < self->_end)
    {
        uint32_t keyLength = readLength(&self->_currentPtr, self->_end);
        // Room for the key itself and for the field-type byte that follows it.
        if (!hasRoom(self->_currentPtr, self->_end, (NSUInteger)keyLength + 1))
            break;

        NSString *key = [[NSString alloc] initWithBytes:self->_currentPtr length:keyLength encoding:NSUTF8StringEncoding];
        self->_currentPtr += keyLength;

        if (key == nil)
            break;

        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;

        if (fieldType == PSKeyValueCoderFieldTypeCustomClass)
        {
            id<PSCoding> value = readObject(&self->_currentPtr, self->_end, self->_tempCoder);
            if (value == nil)
                continue;
            
            dict[key] = value;
        }
        else
            break;
    }
    
    self->_currentPtr = self->_begin;
    
    return dict;
}

- (NSArray *)decodeInt32ArrayForCKey:(const char *)key {
    if (skipToValueForRawKey(self, (void *)key, strlen(key))) {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeInt32Array) {
            int32_t count = readInt32(&self->_currentPtr, self->_end);
            // Four bytes per element, so a count larger than the space left is
            // not a count.
            if (count < 0 || !hasRoom(self->_currentPtr, self->_end, (NSUInteger)count * 4)) {
                self->_currentPtr = self->_end;
                return nil;
            }

            NSMutableArray *array = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)count];

            for (int32_t i = 0; i < count; i++) {
                [array addObject:@(readInt32(&self->_currentPtr, self->_end))];
            }

            return array;
        } else {
            self->_currentPtr--;
            skipField(&self->_currentPtr, self->_end);
            return nil;
        }
    } else {
        return nil;
    }
}

- (NSDictionary *)decodeInt32DictionaryForCKey:(const char *)key {
    if (skipToValueForRawKey(self, (uint8_t const *)key, strlen(key))) {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeInt32Dictionary) {
            if (self->_tempCoder == nil)
                self->_tempCoder = [[PSKeyValueDecoder alloc] init];
            return readInt32Dictionary(&self->_currentPtr, self->_end, self->_tempCoder);
        }
        else {
            skipField(&self->_currentPtr, self->_end);
        }
    }
    
    return nil;
}

- (double)decodeDoubleForCKey:(const char *)key {
    if (skipToValueForRawKey(self, (uint8_t const *)key, strlen(key)))
    {
        uint8_t fieldType = *self->_currentPtr;
        self->_currentPtr++;
        
        if (fieldType == PSKeyValueCoderFieldTypeString)
            return (int32_t)[readString(&self->_currentPtr, self->_end) doubleValue];
        else if (fieldType == PSKeyValueCoderFieldTypeInt32)
            return readInt32(&self->_currentPtr, self->_end);
        else if (fieldType == PSKeyValueCoderFieldTypeInt64)
            return (double)readInt64(&self->_currentPtr, self->_end);
        else if (fieldType == PSKeyValueCoderFieldTypeDouble)
            return readDouble(&self->_currentPtr, self->_end);
        else
        {
            skipField(&self->_currentPtr, self->_end);
            
            return 0;
        }
    }
    
    return 0.0;
}

@end
