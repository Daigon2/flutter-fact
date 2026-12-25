/** JPEG containers for tests, written byte by byte. Their picture data is noise. */

export interface JpegParts {
  width?: number;
  height?: number;
  frame?: number | null;
  frames?: number;
  components?: number;
  scans?: number;
  extras?: Uint8Array[];
  fill?: boolean;
  behind?: string;
  /** Different noise makes a different file. */
  noise?: number;
}

export function segment(marker: number, body: string | number[]): Uint8Array {
  const bytes = typeof body === 'string' ? Buffer.from(body, 'latin1') : Buffer.from(body);
  const length = bytes.length + 2;
  return Buffer.concat([Buffer.from([0xff, marker, length >> 8, length & 0xff]), bytes]);
}

export function jpeg({
  width = 640,
  height = 480,
  frame = 0xc0,
  frames = 1,
  components = 3,
  scans = 1,
  extras = [],
  fill = false,
  behind = '',
  noise = 0x42,
}: JpegParts): Uint8Array {
  const sizes = [8, height >> 8, height & 0xff, width >> 8, width & 0xff, components];
  const colours = Array.from({ length: components }, (_, i) => [i + 1, 0x11, 0]).flat();
  return Buffer.concat([
    Buffer.from([0xff, 0xd8]),
    ...extras,
    segment(0xdb, Array(65).fill(1)),
    ...(frame === null ? [] : Array.from({ length: frames }, () => segment(frame, [...sizes, ...colours]))),
    ...Array.from({ length: scans }, () =>
      Buffer.concat([
        segment(0xc4, Array(20).fill(0)),
        segment(0xda, [components, ...colours.filter((_, i) => i % 3 < 2), 0, 63, 0]),
        // An escaped 0xff and a restart marker belong to the picture data.
        Buffer.from([noise, 0xff, 0x00, 0x13, 0xff, 0xd0, 0x37, ...(fill ? [0xff] : [])]),
      ])),
    Buffer.from([0xff, 0xd9]),
    Buffer.from(behind, 'latin1'),
  ]);
}

/** An EXIF block with the orientation and any other text. */
export function exif({ orientation, little = true, more = '' }: { orientation: number; little?: boolean; more?: string }): Uint8Array {
  const tiff = Buffer.alloc(8 + 2 + 12 + 4);
  const u16 = (value: number, at: number) => little ? tiff.writeUInt16LE(value, at) : tiff.writeUInt16BE(value, at);
  const u32 = (value: number, at: number) => little ? tiff.writeUInt32LE(value, at) : tiff.writeUInt32BE(value, at);
  tiff.write(little ? 'II' : 'MM', 0, 'latin1');
  u16(42, 2);
  u32(8, 4);
  u16(1, 8);
  u16(0x0112, 10);
  u16(3, 12);
  u32(1, 14);
  u16(orientation, 18);
  return segment(0xe1, `Exif\0\0${tiff.toString('latin1')}${more}`);
}
