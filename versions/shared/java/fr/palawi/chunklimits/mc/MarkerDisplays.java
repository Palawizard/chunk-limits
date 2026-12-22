package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.config.Json;
import net.minecraft.nbt.CompoundTag;
import net.minecraft.nbt.StringTag;
import net.minecraft.nbt.Tag;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.Display;
import net.minecraft.world.entity.EntityType;

/** The display entities of the markers; one copy per version that changes how they are made. */
final class MarkerDisplays {
    private MarkerDisplays() {}

    static Display block(ServerLevel level) {
        return new Display.BlockDisplay(EntityType.BLOCK_DISPLAY, level);
    }

    static Display text(ServerLevel level) {
        return new Display.TextDisplay(EntityType.TEXT_DISPLAY, level);
    }

    static void load(Display display, CompoundTag tag) {
        display.load(tag);
    }

    /** A text as its {@code text} tag: the JSON of a component. */
    static Tag plainText(String text) {
        return StringTag.valueOf(Json.write(text).strip());
    }
}
