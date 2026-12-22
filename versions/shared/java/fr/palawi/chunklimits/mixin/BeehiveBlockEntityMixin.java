package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.level.block.entity.BeehiveBlockEntity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * A bee leaves its hive. A refused one would try again on each tick, with honey added to the hive each
 * time it carries nectar, and would be lost with a broken hive. The hive of a client holds no bee.
 */
@Mixin(BeehiveBlockEntity.class)
abstract class BeehiveBlockEntityMixin {
    @Inject(method = "releaseOccupant", at = @At("HEAD"))
    private static void chunklimits$enterRelease(CallbackInfoReturnable<Boolean> cir) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "releaseOccupant", at = @At("RETURN"))
    private static void chunklimits$exitRelease(CallbackInfoReturnable<Boolean> cir) {
        EntityAdds.TRACKER.exitSpared();
    }
}
