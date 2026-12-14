package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.core.ModInfo;
import fr.palawi.chunklimits.mc.EntityAdds;
import java.util.List;
import java.util.function.BooleanSupplier;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.Entity;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * Marks the adds of an entity that arrives through a portal or a cross-dimension teleport, and
 * clears at the start of each level tick, where no add is running, the marks left by a teleport, a
 * world generation or a command that ended with an exception.
 */
@Mixin(ServerLevel.class)
abstract class ServerLevelMixin {
    @Unique
    private static final Logger chunklimits$LOGGER = LoggerFactory.getLogger(ModInfo.MOD_ID);

    @Inject(method = "addDuringTeleport", at = @At("HEAD"))
    private void chunklimits$enterTeleport(Entity entity, CallbackInfo ci) {
        EntityAdds.TRACKER.enterTeleport();
    }

    @Inject(method = "addDuringTeleport", at = @At("RETURN"))
    private void chunklimits$exitTeleport(Entity entity, CallbackInfo ci) {
        EntityAdds.TRACKER.exitTeleport();
    }

    @Inject(method = "tick", at = @At("HEAD"))
    private void chunklimits$clearLeftMarks(BooleanSupplier hasTimeLeft, CallbackInfo ci) {
        List<String> left = EntityAdds.TRACKER.clearLeftMarks();
        if (!left.isEmpty()) {
            chunklimits$LOGGER.warn(
                    "[{}] a call that marks entity adds ended with an exception ({}); the entities added"
                            + " since were taken as coming from it until this tick",
                    ModInfo.MOD_ID,
                    String.join(", ", left));
        }
    }
}
