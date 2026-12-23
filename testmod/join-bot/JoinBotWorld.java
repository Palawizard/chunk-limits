import java.io.DataInputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.Locale;

/**
 * The world changes the smoke test checks on the client side, each turned into one log line:
 * entities added, given their data and removed, teams, block updates, and inventory slot updates. Layouts
 * are the same from 1.20.1 to 26.3 for what is read here, but for how an item is written
 * ({@link JoinBotProfile#itemHasNbt}) ({@code ClientboundAddEntityPacket},
 * {@code ClientboundSetEntityDataPacket}, {@code ClientboundRemoveEntitiesPacket},
 * {@code ClientboundSetPlayerTeamPacket},
 * {@code ClientboundBlockUpdatePacket}, {@code ClientboundSectionBlocksUpdatePacket},
 * {@code ClientboundContainerSetSlotPacket}). Ids are the protocol ids of the registries (entity
 * types, items) and of block states; the smoke test gets them from the test mod. A packet is
 * already in memory, so a line can stop reading before its end.
 */
final class JoinBotWorld {
    private static final int MAX_DATA_BYTES = 256;

    private JoinBotWorld() {}

    static String addEntity(DataInputStream packet) throws IOException {
        int id = JoinBotWire.readVarInt(packet);
        packet.readLong();
        packet.readLong();
        int type = JoinBotWire.readVarInt(packet);
        double x = packet.readDouble();
        double y = packet.readDouble();
        double z = packet.readDouble();
        return String.format(Locale.ROOT, "entity add %d type %d at %.1f %.1f %.1f", id, type, x, y, z);
    }

    /** The data values are not decoded, as their layout depends on each value's type: their first bytes, in hex. */
    static String entityData(DataInputStream packet) throws IOException {
        int id = JoinBotWire.readVarInt(packet);
        return "entity data " + id + " " + HexFormat.of().formatHex(packet.readNBytes(MAX_DATA_BYTES));
    }

    /** The method is 0 for a new team and 1 for a removed one; its colour, members and the rest are not decoded. */
    static String team(DataInputStream packet) throws IOException {
        String name = JoinBotWire.readString(packet);
        int method = packet.readUnsignedByte();
        return "team " + name + " method " + method + " " + HexFormat.of().formatHex(packet.readNBytes(MAX_DATA_BYTES));
    }

    static String removeEntities(DataInputStream packet) throws IOException {
        int count = JoinBotWire.readVarInt(packet);
        StringBuilder line = new StringBuilder("entity remove");
        for (int i = 0; i < count; i++) {
            line.append(' ').append(JoinBotWire.readVarInt(packet));
        }
        return line.toString();
    }

    static String blockUpdate(DataInputStream packet) throws IOException {
        long pos = packet.readLong();
        int state = JoinBotWire.readVarInt(packet);
        // BlockPos.asLong: 26 bits of x, 26 bits of z, 12 bits of y.
        int x = (int) (pos >> 38);
        int y = (int) (pos << 52 >> 52);
        int z = (int) (pos << 26 >> 38);
        return block(x, y, z, state);
    }

    static List<String> sectionBlocksUpdate(DataInputStream packet) throws IOException {
        long section = packet.readLong();
        // SectionPos.asLong: 22 bits of x, 22 bits of z, 20 bits of y.
        int sx = (int) (section >> 42);
        int sy = (int) (section << 44 >> 44);
        int sz = (int) (section << 22 >> 42);
        int count = JoinBotWire.readVarInt(packet);
        List<String> lines = new ArrayList<>();
        for (int i = 0; i < count; i++) {
            long entry = readVarLong(packet);
            // Block state id, then SectionPos.sectionRelativePos: x << 8 | z << 4 | y.
            int state = (int) (entry >>> 12);
            int local = (int) (entry & 0xFFF);
            int x = sx * 16 + (local >> 8 & 15);
            int y = sy * 16 + (local & 15);
            int z = sz * 16 + (local >> 4 & 15);
            lines.add(block(x, y, z, state));
        }
        return lines;
    }

    static String containerSetSlot(DataInputStream packet, JoinBotProfile profile) throws IOException {
        int container = packet.readByte();
        JoinBotWire.readVarInt(packet);
        int slot = packet.readShort();
        Item item = readItem(packet, profile);
        String id = item.count() > 0 ? String.valueOf(item.id()) : "none";
        return "slot container " + container + " slot " + slot + " item " + id + " count " + item.count();
    }

    /** The non-empty slots as {@code slot:item*count}, up to the first item that cannot be skipped. */
    static String containerSetContent(DataInputStream packet, JoinBotProfile profile) throws IOException {
        int container = packet.readUnsignedByte();
        int state = JoinBotWire.readVarInt(packet);
        int slots = JoinBotWire.readVarInt(packet);
        StringBuilder items = new StringBuilder();
        for (int slot = 0; slot < slots; slot++) {
            Item item = readItem(packet, profile);
            if (!item.read()) {
                items.append(" unread from ").append(slot);
                break;
            }
            if (item.count() > 0) {
                items.append(' ')
                        .append(slot)
                        .append(':')
                        .append(item.id())
                        .append('*')
                        .append(item.count());
            }
        }
        return "content container " + container + " state " + state + " slots " + slots + " items" + items;
    }

    /** An item stack; {@code read} is false when the packet cannot be read past it. */
    private record Item(int id, int count, boolean read) {}

    /**
     * Before 1.20.5: a presence flag, the id, a byte count and NBT. From 1.20.5: the count, the id and
     * the data components added and removed; the added ones have no length prefix to skip them, but
     * the items the smoke test gives have none.
     */
    private static Item readItem(DataInputStream packet, JoinBotProfile profile) throws IOException {
        if (profile.itemHasNbt()) {
            if (!packet.readBoolean()) {
                return new Item(0, 0, true);
            }
            int id = JoinBotWire.readVarInt(packet);
            int count = packet.readByte();
            JoinBotText.skipItemNbt(packet, profile.itemNbtHasName());
            return new Item(id, count, true);
        }
        int count = JoinBotWire.readVarInt(packet);
        if (count <= 0) {
            return new Item(0, 0, true);
        }
        int id = JoinBotWire.readVarInt(packet);
        int added = JoinBotWire.readVarInt(packet);
        int removed = JoinBotWire.readVarInt(packet);
        for (int i = 0; added == 0 && i < removed; i++) {
            JoinBotWire.readVarInt(packet);
        }
        return new Item(id, count, added == 0);
    }

    private static String block(int x, int y, int z, int state) {
        return "block " + x + " " + y + " " + z + " state " + state;
    }

    private static long readVarLong(DataInputStream input) throws IOException {
        long value = 0;
        for (int shift = 0; shift < 70; shift += 7) {
            int b = input.readUnsignedByte();
            value |= (long) (b & 0x7f) << shift;
            if ((b & 0x80) == 0) {
                return value;
            }
        }
        throw new IOException("VarLong too long");
    }
}
