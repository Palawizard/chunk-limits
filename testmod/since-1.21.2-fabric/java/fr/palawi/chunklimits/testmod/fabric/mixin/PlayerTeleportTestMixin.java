package fr.palawi.chunklimits.testmod.fabric.mixin;

import fr.palawi.chunklimits.testmod.CqTestCommands;
import java.util.Set;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.world.entity.Relative;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/** Keeps a tagged player in its dimension, as a mod that cancels the teleport does. */
@Mixin(ServerPlayer.class)
abstract class PlayerTeleportTestMixin {
    @Inject(
            method = "teleportTo(Lnet/minecraft/server/level/ServerLevel;DDDLjava/util/Set;FFZ)Z",
            at = @At("HEAD"),
            cancellable = true)
    private void cqtest$stay(
            ServerLevel level,
            double x,
            double y,
            double z,
            Set<Relative> relatives,
            float yaw,
            float pitch,
            boolean resetCamera,
            CallbackInfoReturnable<Boolean> cir) {
        ServerPlayer player = (ServerPlayer) (Object) this;
        if (level != player.level() && CqTestCommands.staysInDimension(player)) {
            cir.setReturnValue(false);
        }
    }
}
