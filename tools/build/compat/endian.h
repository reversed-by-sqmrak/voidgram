#ifndef VG_COMPAT_ENDIAN_H
#define VG_COMPAT_ENDIAN_H

/* the ios 6.1 sdk has no endian.h; the xcode build found the host header */
#include <machine/endian.h>

#ifndef __BYTE_ORDER
#define __BYTE_ORDER BYTE_ORDER
#endif
#ifndef __LITTLE_ENDIAN
#define __LITTLE_ENDIAN LITTLE_ENDIAN
#endif
#ifndef __BIG_ENDIAN
#define __BIG_ENDIAN BIG_ENDIAN
#endif

#endif
