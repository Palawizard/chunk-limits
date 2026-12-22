package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.SpawnEggRefund;
import java.util.Optional;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.entity.Mob;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.SpawnEggItem;
import net.minecraft.world.phys.Vec3;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/** A spawn egg used on a mob of its type, which gives a baby. */
@Mixin(SpawnEggItem.class)
abstract class SpawnEggOffspringMixin {
    @Inject(method = "spawnOffspringFromSpawnEgg", at = @At("HEAD"))
    private static void chunklimits$offspring(
            Player player,
            Mob parent,
            EntityType<? extends Mob> type,
            ServerLevel level,
            Vec3 pos,
            ItemStack stack,
            CallbackInfoReturnable<Optional<Mob>> cir) {
        SpawnEggRefund.start(stack);
    }

    @Inject(method = "spawnOffspringFromSpawnEgg", at = @At("RETURN"))
    private static void chunklimits$offspringDone(
            Player player,
            Mob parent,
            EntityType<? extends Mob> type,
            ServerLevel level,
            Vec3 pos,
            ItemStack stack,
            CallbackInfoReturnable<Optional<Mob>> cir) {
        SpawnEggRefund.end();
    }
}
