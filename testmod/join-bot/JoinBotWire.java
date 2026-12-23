import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.DataInputStream;
import java.io.EOFException;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.zip.DataFormatException;
import java.util.zip.Deflater;
import java.util.zip.Inflater;

/** The wire format of the protocol: packet frames, their compression and the types of their fields. */
final class JoinBotWire {
    private static final int MAX_PACKET = 8 * 1024 * 1024;

    private final DataInputStream in;
    private final OutputStream out;
    private int compressionThreshold = -1;

    JoinBotWire(InputStream in, OutputStream out) {
        this.in = new DataInputStream(in);
        this.out = out;
    }

    /** From the next packet on, both ways. */
    void compressFrom(int threshold) {
        compressionThreshold = threshold;
    }

    /** The first length byte of the next packet, or -1 at the end of the stream. */
    int readFirstByte() throws IOException {
        return in.read();
    }

    void send(Packet packet) throws IOException {
        byte[] body = packet.bytes();
        ByteArrayOutputStream frame = new ByteArrayOutputStream();
        if (compressionThreshold >= 0) {
            ByteArrayOutputStream inner = new ByteArrayOutputStream();
            if (body.length >= compressionThreshold) {
                writeVarInt(inner, body.length);
                Deflater deflater = new Deflater();
                deflater.setInput(body);
                deflater.finish();
                byte[] chunk = new byte[8192];
                while (!deflater.finished()) {
                    inner.write(chunk, 0, deflater.deflate(chunk));
                }
                deflater.end();
            } else {
                writeVarInt(inner, 0);
                inner.write(body);
            }
            body = inner.toByteArray();
        }
        writeVarInt(frame, body.length);
        frame.write(body);
        out.write(frame.toByteArray());
        out.flush();
    }

    /** The body of the next packet, whose first length byte was read already. */
    byte[] readPacket(int firstByte) throws IOException, DataFormatException {
        int length = readVarInt(in, firstByte);
        if (length < 0 || length > MAX_PACKET) {
            throw new IOException("bad packet length " + length);
        }
        byte[] frame = new byte[length];
        in.readFully(frame);
        if (compressionThreshold < 0) {
            return frame;
        }
        DataInputStream frameIn = new DataInputStream(new ByteArrayInputStream(frame));
        int dataLength = readVarInt(frameIn);
        byte[] rest = frameIn.readAllBytes();
        if (dataLength == 0) {
            return rest;
        }
        if (dataLength > MAX_PACKET) {
            throw new IOException("bad uncompressed length " + dataLength);
        }
        Inflater inflater = new Inflater();
        inflater.setInput(rest);
        byte[] data = new byte[dataLength];
        int done = 0;
        while (done < dataLength && !inflater.finished()) {
            int read = inflater.inflate(data, done, dataLength - done);
            if (read == 0 && inflater.needsInput()) {
                break;
            }
            done += read;
        }
        inflater.end();
        if (done < dataLength) {
            throw new IOException("compressed packet ended after " + done + " of " + dataLength + " bytes");
        }
        return data;
    }

    private static byte[] readExactly(DataInputStream input, int length) throws IOException {
        byte[] bytes = input.readNBytes(length);
        if (bytes.length < length) {
            throw new EOFException();
        }
        return bytes;
    }

    static String readString(DataInputStream input) throws IOException {
        int length = readVarInt(input);
        if (length < 0 || length > MAX_PACKET) {
            throw new IOException("bad string length " + length);
        }
        return new String(readExactly(input, length), StandardCharsets.UTF_8);
    }

    static int readVarInt(InputStream input) throws IOException {
        int first = input.read();
        if (first < 0) {
            throw new EOFException();
        }
        return readVarInt(input, first);
    }

    private static int readVarInt(InputStream input, int firstByte) throws IOException {
        int value = 0;
        int b = firstByte;
        for (int shift = 0; shift < 35; shift += 7) {
            if (shift > 0) {
                b = input.read();
                if (b < 0) {
                    throw new EOFException();
                }
            }
            value |= (b & 0x7f) << shift;
            if ((b & 0x80) == 0) {
                return value;
            }
        }
        throw new IOException("VarInt too long");
    }

    private static void writeVarInt(OutputStream output, int value) throws IOException {
        while ((value & ~0x7f) != 0) {
            output.write((value & 0x7f) | 0x80);
            value >>>= 7;
        }
        output.write(value);
    }

    /** A serverbound packet being built: its id, then its fields in protocol order. */
    static final class Packet {
        private final ByteArrayOutputStream bytes = new ByteArrayOutputStream();

        Packet(int packetId) {
            if (packetId < 0) {
                throw new IllegalStateException("packet not available in this protocol version");
            }
            varInt(packetId);
        }

        Packet varInt(int value) {
            try {
                writeVarInt(bytes, value);
            } catch (IOException e) {
                throw new IllegalStateException(e);
            }
            return this;
        }

        Packet string(String value) {
            byte[] utf8 = value.getBytes(StandardCharsets.UTF_8);
            varInt(utf8.length);
            return raw(utf8);
        }

        Packet raw(byte[] value) {
            bytes.write(value, 0, value.length);
            return this;
        }

        Packet bool(boolean value) {
            return u8(value ? 1 : 0);
        }

        Packet u8(int value) {
            bytes.write(value);
            return this;
        }

        Packet u16(int value) {
            return u8(value >>> 8).u8(value & 0xff);
        }

        Packet i32(int value) {
            return i64High(value, 4);
        }

        Packet i64(long value) {
            return i64High(value, 8);
        }

        Packet f32(float value) {
            return i32(Float.floatToIntBits(value));
        }

        Packet f64(double value) {
            return i64(Double.doubleToLongBits(value));
        }

        Packet uuid(UUID value) {
            return i64(value.getMostSignificantBits()).i64(value.getLeastSignificantBits());
        }

        private Packet i64High(long value, int size) {
            for (int i = size - 1; i >= 0; i--) {
                bytes.write((int) (value >>> (8 * i)) & 0xff);
            }
            return this;
        }

        byte[] bytes() {
            return bytes.toByteArray();
        }
    }
}
