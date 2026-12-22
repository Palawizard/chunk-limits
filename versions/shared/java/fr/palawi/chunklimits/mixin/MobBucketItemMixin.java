package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.item.MobBucketItem;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * A mob let out of a bucket is spared: the bucket is emptied anyway.
 */
@Mixin(MobBucketItem.class)
abstract class MobBucketItemMixin {
    @Inject(method = "spawn", at = @At("HEAD"))
    private void chunklimits$enterSpawn(CallbackInfo ci) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "spawn", at = @At("RETURN"))
    private void chunklimits$exitSpawn(CallbackInfo ci) {
        EntityAdds.TRACKER.exitSpared();
    }
}
