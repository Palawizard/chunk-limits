package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.ModInfo;
import net.minecraft.nbt.CompoundTag;
import net.minecraft.nbt.StringTag;
import net.minecraft.nbt.Tag;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.util.ProblemReporter;
import net.minecraft.world.entity.Display;
import net.minecraft.world.entity.EntityTypes;
import net.minecraft.world.level.storage.TagValueInput;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/** The display entities of the markers; one copy per version that changes how they are made. */
final class MarkerDisplays {
    private static final Logger LOGGER = LoggerFactory.getLogger(ModInfo.MOD_ID);

    private MarkerDisplays() {}

    static Display block(ServerLevel level) {
        return new Display.BlockDisplay(EntityTypes.BLOCK_DISPLAY, level);
    }

    static Display text(ServerLevel level) {
        return new Display.TextDisplay(EntityTypes.TEXT_DISPLAY, level);
    }

    static void load(Display display, CompoundTag tag) {
        // Logs what the game could not read of the tag as a warning.
        try (ProblemReporter.ScopedCollector problems =
                new ProblemReporter.ScopedCollector(display.problemPath(), LOGGER)) {
            display.load(TagValueInput.create(problems, display.registryAccess(), tag));
        }
    }

    /** A text as its {@code text} tag: a component made of a string alone. */
    static Tag plainText(String text) {
        return StringTag.valueOf(text);
    }
}
