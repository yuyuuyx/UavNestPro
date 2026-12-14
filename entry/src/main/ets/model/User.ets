/**
 * 账号、角色与会话模型。
 */
export enum UserRole {
  Visitor = 'visitor',
  Operator = 'operator',
  Admin = 'admin'
}

/** 功能权限。 */
export enum Permission {
  Monitor = 'monitor',
  Control = 'control',
  Config = 'config',
  Audit = 'audit',
  ManageUsers = 'manageUsers'
}

/**
 * 角色对应的权限集合。
 *
 * @param role 用户角色
 * @returns 权限列表
 */
export function permissionsOf(role: UserRole): Permission[] {
  if (role === UserRole.Admin) {
    return [Permission.Monitor, Permission.Control, Permission.Config, Permission.Audit, Permission.ManageUsers];
  }
  if (role === UserRole.Operator) {
    return [Permission.Monitor, Permission.Control];
  }
  return [Permission.Monitor];
}

/** 本地账号。演示项目明文保存密码，正式项目必须改为服务端鉴权与哈希存储。 */
export class Account {
  id: string = '';
  username: string = '';
  password: string = '';
  displayName: string = '';
  avatarUri: string = '';
  role: UserRole = UserRole.Visitor;
  createdAt: number = 0;

  /**
   * 复制账号，避免调用方直接修改仓储内部状态。
   *
   * @returns 新账号对象
   */
  clone(): Account {
    const copy: Account = new Account();
    copy.id = this.id;
    copy.username = this.username;
    copy.password = this.password;
    copy.displayName = this.displayName;
    copy.avatarUri = this.avatarUri;
    copy.role = this.role;
    copy.createdAt = this.createdAt;
    return copy;
  }
}

/** 登录会话。 */
export class Session {
  accountId: string = '';
  username: string = '';
  displayName: string = '';
  avatarUri: string = '';
  role: UserRole = UserRole.Visitor;
  issuedAt: number = 0;
  expiresAt: number = 0;

  /**
   * 复制会话。
   *
   * @returns 新会话对象
   */
  clone(): Session {
    const copy: Session = new Session();
    copy.accountId = this.accountId;
    copy.username = this.username;
    copy.displayName = this.displayName;
    copy.avatarUri = this.avatarUri;
    copy.role = this.role;
    copy.issuedAt = this.issuedAt;
    copy.expiresAt = this.expiresAt;
    return copy;
  }
}

/** 账号持久化结构。 */
export interface AccountDto {
  id?: string;
  username?: string;
  password?: string;
  displayName?: string;
  avatarUri?: string;
  role?: string;
  createdAt?: number;
}

/** 会话持久化结构。 */
export interface SessionDto {
  accountId?: string;
  username?: string;
  displayName?: string;
  avatarUri?: string;
  role?: string;
  issuedAt?: number;
  expiresAt?: number;
}

/**
 * 字符串还原为角色。
 *
 * @param raw 原始字符串
 * @returns 角色
 */
export function roleOf(raw: string | undefined): UserRole {
  if (raw === UserRole.Admin) {
    return UserRole.Admin;
  }
  if (raw === UserRole.Operator || raw === 'user') {
    return UserRole.Operator;
  }
  return UserRole.Visitor;
}

/**
 * DTO 转账号。
 *
 * @param dto 持久化结构
 * @returns 账号对象
 */
export function accountFromDto(dto: AccountDto): Account {
  const account: Account = new Account();
  account.id = dto.id === undefined ? '' : dto.id;
  account.username = dto.username === undefined ? '' : dto.username;
  account.password = dto.password === undefined ? '' : dto.password;
  account.displayName = dto.displayName === undefined ? '' : dto.displayName;
  account.avatarUri = dto.avatarUri === undefined ? '' : dto.avatarUri;
  account.role = roleOf(dto.role);
  account.createdAt = dto.createdAt === undefined ? 0 : dto.createdAt;
  return account;
}

/**
 * 账号转 DTO。
 *
 * @param account 账号
 * @returns 持久化结构
 */
export function accountToDto(account: Account): AccountDto {
  const dto: AccountDto = {
    id: account.id,
    username: account.username,
    password: account.password,
    displayName: account.displayName,
    avatarUri: account.avatarUri,
    role: account.role,
    createdAt: account.createdAt
  };
  return dto;
}

/**
 * DTO 转会话。
 *
 * @param dto 持久化结构
 * @returns 会话对象
 */
export function sessionFromDto(dto: SessionDto): Session {
  const session: Session = new Session();
  session.accountId = dto.accountId === undefined ? '' : dto.accountId;
  session.username = dto.username === undefined ? '' : dto.username;
  session.displayName = dto.displayName === undefined ? '' : dto.displayName;
  session.avatarUri = dto.avatarUri === undefined ? '' : dto.avatarUri;
  session.role = roleOf(dto.role);
  session.issuedAt = dto.issuedAt === undefined ? 0 : dto.issuedAt;
  session.expiresAt = dto.expiresAt === undefined ? 0 : dto.expiresAt;
  return session;
}

/**
 * 会话转 DTO。
 *
 * @param session 会话
 * @returns 持久化结构
 */
export function sessionToDto(session: Session): SessionDto {
  const dto: SessionDto = {
    accountId: session.accountId,
    username: session.username,
    displayName: session.displayName,
    avatarUri: session.avatarUri,
    role: session.role,
    issuedAt: session.issuedAt,
    expiresAt: session.expiresAt
  };
  return dto;
}
