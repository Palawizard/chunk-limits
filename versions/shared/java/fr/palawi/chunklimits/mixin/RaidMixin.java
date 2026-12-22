package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.entity.raid.Raid;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * A raider joins its wave before it is added and the raid never checks the add: a refused raider
 * would stay in the wave, and the raid could not end.
 */
@Mixin(Raid.class)
abstract class RaidMixin {
    @Inject(method = "joinRaid", at = @At("HEAD"))
    private void chunklimits$enterJoinRaid(CallbackInfo ci) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "joinRaid", at = @At("RETURN"))
    private void chunklimits$exitJoinRaid(CallbackInfo ci) {
        EntityAdds.TRACKER.exitSpared();
    }
}
