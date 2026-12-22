package fr.palawi.chunklimits.mc;

import net.minecraft.nbt.CompoundTag;
import net.minecraft.nbt.StringTag;
import net.minecraft.nbt.Tag;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.util.ProblemReporter;
import net.minecraft.world.entity.Display;
import net.minecraft.world.entity.EntityTypes;
import net.minecraft.world.level.storage.TagValueInput;

/** The display entities of the markers; one copy per version that changes how they are made. */
final class MarkerDisplays {
    private MarkerDisplays() {}

    static Display block(ServerLevel level) {
        return new Display.BlockDisplay(EntityTypes.BLOCK_DISPLAY, level);
    }

    static Display text(ServerLevel level) {
        return new Display.TextDisplay(EntityTypes.TEXT_DISPLAY, level);
    }

    static void load(Display display, CompoundTag tag) {
        display.load(TagValueInput.create(ProblemReporter.DISCARDING, display.registryAccess(), tag));
    }

    /** A text as its {@code text} tag: a component made of a string alone. */
    static Tag plainText(String text) {
        return StringTag.valueOf(text);
    }
}
