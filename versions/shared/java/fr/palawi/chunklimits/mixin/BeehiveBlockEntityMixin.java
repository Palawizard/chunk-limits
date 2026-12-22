package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.block.entity.BeehiveBlockEntity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Unique;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * Bees leave their hive, on its tick or all at once when it is broken or emptied. A refused one would
 * try again on each tick, with honey added to the hive each time it carries nectar, and would be lost
 * with a broken hive.
 */
@Mixin(BeehiveBlockEntity.class)
abstract class BeehiveBlockEntityMixin {
    // Only the server ticks a hive.
    @Inject(method = "tickOccupants", at = @At("HEAD"))
    private static void chunklimits$enterTick(CallbackInfo ci) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "tickOccupants", at = @At("RETURN"))
    private static void chunklimits$exitTick(CallbackInfo ci) {
        EntityAdds.TRACKER.exitSpared();
    }

    // From 1.20.5 a client knows the bees of a hive it places, and empties it too when it takes honey.
    @Inject(method = "releaseAllOccupants", at = @At("HEAD"))
    private void chunklimits$enterRelease(CallbackInfoReturnable<?> cir) {
        if (chunklimits$onServer()) {
            EntityAdds.TRACKER.enterSpared();
        }
    }

    @Inject(method = "releaseAllOccupants", at = @At("RETURN"))
    private void chunklimits$exitRelease(CallbackInfoReturnable<?> cir) {
        if (chunklimits$onServer()) {
            EntityAdds.TRACKER.exitSpared();
        }
    }

    @Unique
    private boolean chunklimits$onServer() {
        Level level = ((BeehiveBlockEntity) (Object) this).getLevel();
        return level != null && !level.isClientSide();
    }
}
