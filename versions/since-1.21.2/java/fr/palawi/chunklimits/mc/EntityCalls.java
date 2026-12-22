package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.mixin.LivingEntityInvoker;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.LivingEntity;
import net.minecraft.world.entity.decoration.BlockAttachedEntity;
import net.minecraft.world.item.ItemStack;

/** Drops of the game; one copy per version that changes their signature. */
final class EntityCalls {
    private EntityCalls() {}

    static void drop(Entity entity, ServerLevel level, ItemStack item) {
        entity.spawnAtLocation(level, item);
    }

    /** Drops an item frame or a painting as an item; it stays in the level. */
    static void dropItem(BlockAttachedEntity hanging, ServerLevel level) {
        hanging.dropItem(level, null);
    }

    /** The saddle, the chest or the like that the game drops with the entity. */
    static void dropEquipment(LivingEntity living, ServerLevel level) {
        ((LivingEntityInvoker) living).chunklimits$dropEquipment(level);
    }
}
